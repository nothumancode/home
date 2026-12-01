#!/usr/bin/env bash
# One command from a bare Linux host to this Home Manager configuration:
#
#   curl -fsSL https://raw.githubusercontent.com/nothumancode/home/main/bootstrap.sh | bash
#
# For the account that runs it (rodat, cua or root) on x86_64-linux or aarch64-linux, it
#
#   1. installs Determinate Nix when the host has none,
#   2. makes the Nix daemon trust the binary caches (the only step that needs root, and
#      only when the host does not trust them yet),
#   3. downloads the generation CI built for the commit: nothing is evaluated or built here,
#   4. activates it,
#   5. clones this repository to ~/.config/home-manager, and
#   6. lists the logins the tools need and offers to run the missing ones.
#
# Safe to run again: every step checks what is already there.
#
#   bootstrap.sh [--ref BRANCH|COMMIT] [--build] [--no-logins]
#
#   --ref        the branch or full commit to set up (default: main)
#   --build      when the caches lack the generation, evaluate and build it here without
#                asking (otherwise it asks, and stops when nobody can answer)
#   --no-logins  list the missing logins without offering to run them
set -euo pipefail

repo=nothumancode/home
ref=main
build=ask
logins=offer

# The binary caches, as in modules/nix/caches.nix ('nix flake check' fails when they differ).
substituters="https://thehuman.cachix.org https://nixpkgs-python.cachix.org https://cache.numtide.com"
trusted_substituters="https://thehuman.cachix.org https://nixpkgs-python.cachix.org https://devenv.cachix.org https://cache.numtide.com"
trusted_public_keys="thehuman.cachix.org-1:5e++Y7TlcHLBOmHnqv1bmgUp0QuFJn+XCzN/V0Y5/6w= nixpkgs-python.cachix.org-1:hxjI7pFxTyuTHn2NkvWCrAUcNZLNS3ZAvfYNuYifcEU= devenv.cachix.org-1:w1cLUi8dv3hnoSPGAuibQv+f9TZLr6cv/Hm9XgU50cw= niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="

# CI pushes every generation to this cache and lists them on the repository's
# 'generations' branch: revs/COMMIT/SYSTEM and refs/BRANCH/SYSTEM hold one line per
# account, "ACCOUNT HOME STORE-PATH" (refs/ files start with "rev COMMIT").
generations_cache=https://thehuman.cachix.org
generations_url=${HOME_GENERATIONS_URL:-https://raw.githubusercontent.com/$repo/generations}

say() { printf 'bootstrap: %s\n' "$*" >&2; }
die() {
  say "$@"
  exit 1
}

started=$(date +%s)
step_started=$started
# Prints how long the step that just ended took.
took() {
  local now
  now=$(date +%s)
  say "$1 ($((now - step_started)) s)"
  step_started=$now
}

# Whether somebody can answer a question: the script itself may arrive on stdin.
interactive() { [ -t 2 ] && { : </dev/tty; } 2>/dev/null; }

as_root() {
  if [ "$(id -u)" -eq 0 ]; then
    "$@"
  elif command -v sudo >/dev/null 2>&1; then
    sudo "$@"
  else
    die "this step needs root and there is no sudo: $*"
  fi
}

fetch() { curl -fsSL --retry 2 "$1" 2>/dev/null; }

is_commit() { [[ $1 =~ ^[0-9a-f]{40}$ ]]; }

# The commit a branch of the repository is at, read the way git does: no API, no rate limit.
branch_head() {
  fetch "https://github.com/$repo.git/info/refs?service=git-upload-pack" | tr -d '\0' |
    awk -v ref="refs/heads/$1" '$2 == ref { print substr($1, 5); exit }'
}

install_nix() {
  local arguments=(install)
  if [ ! -d /run/systemd/system ]; then
    [ "$(id -u)" -eq 0 ] || die "this host runs no systemd, so Nix gets no daemon and only root could use it. Run this as root, or install Nix with a daemon first (on WSL: set systemd=true under [boot] in /etc/wsl.conf)"
    arguments=(install linux --init none)
  fi
  # An install that was interrupted leaves its receipt, and the installer then does nothing.
  if [ -e /nix/receipt.json ] && [ -x /nix/nix-installer ]; then
    say "an earlier install of Nix did not finish; removing it first"
    as_root /nix/nix-installer uninstall --no-confirm >&2
  fi
  say "installing Determinate Nix"
  curl --proto '=https' --tlsv1.2 -fsSL https://install.determinate.systems/nix |
    sh -s -- "${arguments[@]}" --no-confirm \
      --extra-conf "extra-substituters = $substituters" \
      --extra-conf "extra-trusted-substituters = $trusted_substituters" \
      --extra-conf "extra-trusted-public-keys = $trusted_public_keys" >&2
  command -v nix >/dev/null 2>&1 || die "the installer finished, but there is no nix in /nix/var/nix/profiles/default/bin"
}

# A setting as the daemon reads it: /etc/nix/nix.conf without this account's own nix.conf.
daemon_setting() {
  env -u NIX_CONFIG NIX_USER_CONF_FILES="" XDG_CONFIG_HOME=/nonexistent \
    nix --extra-experimental-features nix-command config show "$1" 2>/dev/null || true
}

caches_trusted() {
  local allowed keys url key
  allowed=" $(daemon_setting substituters) $(daemon_setting trusted-substituters) "
  keys=" $(daemon_setting trusted-public-keys) "
  for url in $trusted_substituters; do
    [[ $allowed == *" $url "* || $allowed == *" $url/ "* ]] || return 1
  done
  for key in $trusted_public_keys; do
    [[ $keys == *" $key "* ]] || return 1
  done
}

# Writes the caches to the daemon's configuration, in the block 'trust-caches' maintains,
# and restarts the daemon. Never trusted-users: that would let every process of the
# account reconfigure the daemon.
trust_caches() {
  local target=/etc/nix/nix.conf begin="# BEGIN home-manager caches" end="# END home-manager caches" new
  if grep -Eqs '^[[:space:]]*!?include[[:space:]]+.*nix\.custom\.conf' /etc/nix/nix.conf; then
    target=/etc/nix/nix.custom.conf
  fi
  new=$(mktemp)
  if [ -f "$target" ]; then
    awk -v begin="$begin" -v end="$end" '$0 == begin { skip = 1 } !skip { print } $0 == end { skip = 0 }' "$target" >"$new"
  fi
  printf '%s\n' "$begin" \
    "extra-substituters = $substituters" \
    "extra-trusted-substituters = $trusted_substituters" \
    "extra-trusted-public-keys = $trusted_public_keys" \
    "$end" >>"$new"
  say "adding the binary caches to $target"
  as_root install -D -m 0644 "$new" "$target"
  rm -f "$new"
  if [ -d /run/systemd/system ] && command -v systemctl >/dev/null 2>&1; then
    as_root systemctl restart nix-daemon.service
  elif [ "$(id -u)" -ne 0 ]; then
    # A daemon somebody started by hand still runs with the old settings. Root reads the
    # new ones itself, so the download goes through root.
    download_as_root=1
    say "no systemd here: restart the Nix daemon yourself so that later switches use the caches"
  fi
}

in_cache() {
  local hash=${1#/nix/store/}
  [ -e "$1" ] || curl -fsS -o /dev/null "$generations_cache/${hash%%-*}.narinfo" 2>/dev/null
}

# Sets 'path' and 'generation_rev' from what CI published, or leaves 'path' empty.
find_generation() {
  local rev="" manifest="" entry accounts home
  path="" generation_rev=""
  if is_commit "$ref"; then
    rev=$ref
  else
    rev=$(branch_head "$ref" || true)
  fi
  if [ -n "$rev" ] && manifest=$(fetch "$generations_url/revs/$rev/$system"); then
    generation_rev=$rev
  elif ! is_commit "$ref" && manifest=$(fetch "$generations_url/refs/$ref/$system"); then
    generation_rev=$(awk '$1 == "rev" { print $2 }' <<<"$manifest")
    say "CI has published no generation for ${rev:0:7} yet; the newest it built on $ref is ${generation_rev:0:7}"
  else
    say "CI has published no generation for ${rev:-$ref} on $system"
    wanted_rev=$rev
    return 0
  fi
  wanted_rev=$generation_rev
  entry=$(awk -v account="$user" '$1 == account { print $2, $3 }' <<<"$manifest")
  if [ -z "$entry" ]; then
    accounts=$(awk '$1 != "rev" { printf "%s ", $1 }' <<<"$manifest")
    die "this configuration has no account '$user' (it has: ${accounts% }); run this as one of them"
  fi
  read -r home path <<<"$entry"
  [ "$home" = "$HOME" ] || die "the configuration for '$user' expects the home $home, and HOME is $HOME"
  [[ $path =~ ^/nix/store/[a-z0-9]{32}-home-manager-generation$ ]] || die "not a Home Manager generation: $path"
  if ! in_cache "$path"; then
    say "$generations_cache no longer has $path"
    path=""
  fi
}

# The slow path, never taken silently: evaluates the flake here and says what the caches
# lack before anything is built.
build_generation() {
  local flake attribute plan count names
  [ -z "${download_as_root:-}" ] || die "restart the Nix daemon so that it uses the caches, then run this again"
  if [ -n "$wanted_rev" ]; then
    flake="github:$repo/$wanted_rev"
  else
    flake="git+https://github.com/$repo?ref=$ref"
  fi
  attribute="$flake#legacyPackages.$system.homeConfigurations.$user.activationPackage"
  say "evaluating $flake on this host instead"
  plan=$(nix "${nix_options[@]}" build --dry-run "$attribute" 2>&1) || {
    printf '%s\n' "$plan" >&2
    die "could not evaluate $attribute"
  }
  count=$(grep -c '\.drv$' <<<"$plan" || true)
  if [ "$count" -gt 0 ]; then
    names=$(grep '\.drv$' <<<"$plan" | sed -e 's|.*/[a-z0-9]*-||' -e 's|\.drv$||' | head -n 20 | paste -sd ' ')
    say "the caches lack $count derivations, which this host would build itself: $names$([ "$count" -le 20 ] || echo " and $((count - 20)) more")"
    if [ "$build" != yes ]; then
      interactive || die "not building them unasked: run this again with --build, or once CI has built ${wanted_rev:-$ref}"
      read -r -p "bootstrap: build them here now? [y/N] " answer </dev/tty
      [[ $answer == [yY]* ]] || die "stopped; run this again once CI has built ${wanted_rev:-$ref}"
    fi
  fi
  path=$(nix "${nix_options[@]}" build --no-link --print-out-paths "$attribute")
  generation_rev=$wanted_rev
}

clone_repository() {
  local directory=$HOME/.config/home-manager git=$path/home-path/bin/git head
  if [ -d "$directory/.git" ]; then
    say "$directory is already a clone; left as it is"
  elif [ -n "$(ls -A "$directory" 2>/dev/null)" ]; then
    say "$directory exists and is not a clone of the repository; left as it is"
    return 0
  else
    mkdir -p "$directory"
    if ! "$git" clone --quiet "https://github.com/$repo" "$directory" ||
      ! "$git" -C "$directory" -c advice.detachedHead=false checkout --quiet "$ref"; then
      say "could not clone https://github.com/$repo to $directory; clone it yourself before the next 'home-manager switch'"
      return 0
    fi
  fi
  head=$("$git" -C "$directory" rev-parse HEAD 2>/dev/null || true)
  if [ -n "$head" ] && [ -n "$generation_rev" ] && [ "$head" != "$generation_rev" ]; then
    say "the clone is at ${head:0:7} and the active generation was built from ${generation_rev:0:7}: 'home-manager switch -b backup' moves to the clone"
  fi
}

main() {
  while [ "$#" -gt 0 ]; do
    case $1 in
      --ref)
        [ "$#" -ge 2 ] || die "--ref needs a branch or a commit"
        ref=$2
        shift
        ;;
      --build) build=yes ;;
      --no-logins) logins=list ;;
      -h | --help)
        echo "usage: bootstrap.sh [--ref BRANCH|COMMIT] [--build] [--no-logins]"
        exit 0
        ;;
      *) die "unknown argument: $1 (usage: bootstrap.sh [--ref BRANCH|COMMIT] [--build] [--no-logins])" ;;
    esac
    shift
  done

  [ "$(uname -s)" = Linux ] || die "this configuration is for Linux"
  case $(uname -m) in
    x86_64) system=x86_64-linux ;;
    aarch64 | arm64) system=aarch64-linux ;;
    *) die "no configuration for $(uname -m)" ;;
  esac
  command -v curl >/dev/null 2>&1 || die "install curl first"
  # Containers often start commands with neither set, and activation checks both.
  user=$(id -un)
  export USER=$user HOME=${HOME:-$(getent passwd "$user" | cut -d: -f6)}
  export PATH=$PATH:/nix/var/nix/profiles/default/bin
  # A certificate bundle that is not there breaks every download of the tools in the profile.
  if [ -n "${NIX_SSL_CERT_FILE:-}" ] && [ ! -r "$NIX_SSL_CERT_FILE" ]; then
    unset NIX_SSL_CERT_FILE
  fi
  nix_options=(--extra-experimental-features "nix-command flakes" --option extra-substituters "$substituters")
  quiet=()
  # Ctrl-C stops the setup, not only the download it interrupts.
  trap 'die "interrupted"' INT

  if command -v nix >/dev/null 2>&1; then
    if caches_trusted; then
      say "Nix is installed and trusts the binary caches"
    else
      trust_caches
      took "the Nix daemon trusts the binary caches"
    fi
  else
    install_nix
    took "Nix installed, trusting the binary caches"
  fi

  find_generation
  if [ -n "$path" ] && nix-store --check-validity "$path" 2>/dev/null; then
    say "$path is already in the store"
  elif [ -n "$path" ]; then
    say "downloading $path"
    # A terminal gets Nix's progress bar; a log gets no line per store path.
    [ -t 2 ] || quiet=(--quiet)
    if [ -n "${download_as_root:-}" ]; then
      as_root "$(command -v nix)" "${nix_options[@]}" build --no-link "${quiet[@]}" "$path"
    else
      nix "${nix_options[@]}" build --no-link "${quiet[@]}" "$path"
    fi || {
      say "the caches do not have all of $path"
      path=""
    }
  fi
  [ -n "$path" ] || build_generation
  took "generation ready"

  HOME_MANAGER_BACKUP_EXT=backup HOME_MANAGER_BACKUP_OVERWRITE=1 "$path/activate"
  took "activated"

  clone_repository

  if [ -d /run/systemd/system ] && [ "$(id -u)" -ne 0 ] &&
    [ "$(loginctl show-user "$user" --property Linger --value 2>/dev/null)" = no ]; then
    say "user services (cns, brain) stop when you log out; to keep them running: sudo loginctl enable-linger $user"
  fi

  # In the logins step, Ctrl-C ends one login and the list goes on.
  trap - INT
  if [ ! -x "$path/home-path/bin/logins" ]; then
    say "this generation has no 'logins' command; the README lists the logins"
  elif [ "$logins" = offer ] && interactive; then
    "$path/home-path/bin/logins" --setup </dev/tty || true
  else
    "$path/home-path/bin/logins" || true
  fi

  say "done in $(($(date +%s) - started)) s; open a new shell to use the profile"
}

# The whole file is read before anything runs, and nothing reads the rest of a piped script.
main "$@" </dev/null
