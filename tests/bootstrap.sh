#!/usr/bin/env bash
# Sets up fresh hosts with bootstrap.sh, in Docker, and fails unless each ends on the
# generation CI built, activated, with nothing built on the host.
#
#   tests/bootstrap.sh [--ref BRANCH|COMMIT] [bare|nix|image]...
#
# One host per account (default: all three):
#
#   bare   rodat with sudo on a systemd host without Nix: the bootstrap installs it
#   nix    cua with sudo on a systemd host whose Determinate Nix does not know the caches:
#          the bootstrap adds them and restarts the daemon; 'home-manager switch' follows
#   image  root in a container without systemd, on an image with Determinate Nix and the
#          caches baked in (README "A base image"): no privileged step is left
#
# CI runs it for the commit it has just built and published.
set -euo pipefail
cd "$(dirname "$0")/.."

ref=main
hosts=()
while [ "$#" -gt 0 ]; do
  case $1 in
    --ref)
      ref=$2
      shift
      ;;
    bare | nix | image) hosts+=("$1") ;;
    *)
      echo "usage: tests/bootstrap.sh [--ref BRANCH|COMMIT] [bare|nix|image]..." >&2
      exit 2
      ;;
  esac
  shift
done
[ "${#hosts[@]}" -gt 0 ] || hosts=(bare nix image)

log=$(mktemp)
fail() {
  cat "$log"
  printf '\nFAIL: %s\n' "$*" >&2
  exit 1
}

# Runs a command on a host as an account, in a new login shell, the way SSH would.
on() {
  local host=$1 account=$2 uid session=()
  shift 2
  uid=$(docker exec "$host" id -u "$account")
  if docker exec "$host" test -d "/run/user/$uid"; then
    session=(--env "XDG_RUNTIME_DIR=/run/user/$uid" --env "DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$uid/bus")
  fi
  docker exec --interactive --user "$account" --env "USER=$account" "${session[@]}" \
    ${HOME_GENERATIONS_URL:+--env "HOME_GENERATIONS_URL=$HOME_GENERATIONS_URL"} \
    "$host" bash -lc "$*"
}

# What the host built itself. Activation's profile, the installer's self-tests and the
# news file of 'home-manager switch' are the host's own; everything else comes from a cache.
read -r -d '' built_here <<'EOF' || true
set -o pipefail
nix path-info --all --json --json-format 1 | jq -r '
  (if type == "array" then . else to_entries | map(.value + {path: .key}) end)[]
  | select(.ultimate == true) | .path
  | select(test("-(user-environment|self-test-[a-z]+-[0-9]+|hm-news\\.json)$") | not)'
EOF

install_nix='curl --proto "=https" --tlsv1.2 -fsSL https://install.determinate.systems/nix | sh -s --'
substituters="" trusted_substituters="" trusted_public_keys=""
eval "$(grep -E '^(substituters|trusted_substituters|trusted_public_keys)=' bootstrap.sh)"

echo "== building the host images"
docker build --quiet --tag home-bootstrap-host - >/dev/null <<'EOF'
FROM ubuntu:24.04
RUN apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      systemd systemd-sysv dbus dbus-user-session libpam-systemd sudo curl ca-certificates \
 && rm -rf /var/lib/apt/lists/* \
 && (userdel -r ubuntu 2>/dev/null || true) \
 && mkdir -p /var/lib/systemd/linger \
 && for account in rodat cua; do \
      useradd -m -s /bin/bash "$account" \
      && echo "$account ALL=(ALL) NOPASSWD:ALL" >"/etc/sudoers.d/$account" \
      && touch "/var/lib/systemd/linger/$account"; \
    done
STOPSIGNAL SIGRTMIN+3
CMD ["/sbin/init"]
EOF
docker build --quiet --tag home-bootstrap-image - >/dev/null <<EOF
FROM home-bootstrap-host
RUN $install_nix install linux --init none --no-confirm \
      --extra-conf "extra-substituters = $substituters" \
      --extra-conf "extra-trusted-substituters = $trusted_substituters" \
      --extra-conf "extra-trusted-public-keys = $trusted_public_keys"
CMD ["sleep", "infinity"]
EOF

for host in "${hosts[@]}"; do
  name=home-bootstrap-$host
  docker rm --force "$name" >/dev/null 2>&1 || true
  case $host in
    bare) account=rodat ;;
    nix) account=cua ;;
    image) account=root ;;
  esac
  printf '\n== %s: %s on a fresh host\n' "$host" "$account"
  if [ "$host" = image ]; then
    docker run --detach --name "$name" home-bootstrap-image >/dev/null
  else
    docker run --detach --name "$name" --privileged --cgroupns=host --tmpfs /run --tmpfs /run/lock \
      --volume /sys/fs/cgroup:/sys/fs/cgroup:rw home-bootstrap-host >/dev/null
    for _ in $(seq 60); do
      if docker exec "$name" test -S "/run/user/$(docker exec "$name" id -u "$account")/bus"; then
        break
      fi
      sleep 1
    done
  fi
  if [ "$host" = nix ]; then
    on "$name" "$account" "$install_nix install --no-confirm" >"$log" 2>&1 || fail "$host: could not install Nix"
  fi

  # The script arrives on stdin, as with 'curl | bash'.
  on "$name" "$account" "bash -s -- --ref $ref" <bootstrap.sh 2>&1 | tee "$log" | grep -E '^bootstrap: |^  [a-z]+ ' ||
    fail "$host: the bootstrap failed"
  if grep -q '^bootstrap: evaluating' "$log"; then
    fail "$host: the caches did not have the generation, so the host evaluated the flake"
  fi

  on "$name" "$account" 'readlink -f ~/.local/state/home-manager/gcroots/current-home' >"$log" 2>&1 || true
  grep -qx '/nix/store/.*-home-manager-generation' "$log" || fail "$host: no generation is active"
  on "$name" "$account" 'git -C ~/.config/home-manager rev-parse HEAD' >"$log" 2>&1 ||
    fail "$host: ~/.config/home-manager is not a clone of the repository"
  on "$name" "$account" "$built_here" >"$log" 2>&1 || fail "$host: could not list the store"
  ! grep -q '^/nix/store/' "$log" || fail "$host: built on the host instead of downloaded"

  if on "$name" "$account" logins >"$log" 2>&1; then
    fail "$host: 'logins' finds nothing missing on a host that never logged in"
  fi
  grep -q 'run: doppler login' "$log" || fail "$host: 'logins' does not name the Doppler login"
  on "$name" "$account" 'pi --version' >"$log" 2>&1 || true
  grep -q "Run 'doppler login'" "$log" || fail "$host: pi does not say that it needs 'doppler login'"

  on "$name" "$account" "bash -s -- --ref $ref" <bootstrap.sh >"$log" 2>&1 || fail "$host: the second run failed"
  if [ "$host" = nix ]; then
    on "$name" "$account" 'home-manager switch -b backup' >"$log" 2>&1 ||
      fail "$host: 'home-manager switch -b backup' failed after the bootstrap"
    on "$name" "$account" "$built_here" >"$log" 2>&1 || fail "$host: could not list the store"
    ! grep -q '^/nix/store/' "$log" || fail "$host: 'home-manager switch -b backup' built on the host what CI had built"
  fi
  docker rm --force "$name" >/dev/null
  echo "ok: $host"
done
