#!/usr/bin/env bash
# Puts root of a bare x86_64 Linux container on this Home Manager configuration: unpacks
# Nix, downloads the generation CI built from the binary cache and activates it. Nothing
# is built, so it also works where Nix cannot build (gVisor, which Modal builds images on).
#
#   bootstrap.sh [GENERATION]
#
# GENERATION is a flake reference, evaluated here (default: github:nothumancode/home#root;
# name a commit as github:nothumancode/home/COMMIT#root), or the store path of a
# generation. sandboxes/modal/home.py runs this in its image build. A workstation does
# not need it: install Nix, then `nix run github:nothumancode/home` (README).
set -euo pipefail

generation=${1:-github:nothumancode/home#root}
cache_url=https://thehuman.cachix.org
cache_key=thehuman.cachix.org-1:5e++Y7TlcHLBOmHnqv1bmgUp0QuFJn+XCzN/V0Y5/6w=

# The Nix installed when the container has none: the official binary release.
nix_version=2.36.0
nix_sha256=c4d1aed088f62aa729823cffa3269e880de6ce6102fecb8909f2821eedb2f2eb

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

[[ $(uname -s)-$(uname -m) == Linux-x86_64 && $(id -u) == 0 ]] ||
  die "for root on x86_64 Linux; anywhere else: nix run github:nothumancode/home"
# Containers often start commands with neither set.
export USER=root HOME=${HOME:-/root}
export PATH=$HOME/.nix-profile/bin:/nix/var/nix/profiles/default/bin:$PATH

# Unpacks the official binary release into /nix (single-user, no daemon, no build users).
# No installer runs: the installers build a profile, which fails under gVisor.
install_nix() {
  local tool name=nix-$nix_version-x86_64-linux tmp nix
  for tool in curl tar xz sha256sum; do
    command -v "$tool" >/dev/null 2>&1 || die "install $tool first (apt-get install curl ca-certificates xz-utils)"
  done
  tmp=$(mktemp -d)
  say "installing Nix $nix_version"
  curl -fsSL --retry 3 "https://releases.nixos.org/nix/nix-$nix_version/$name.tar.xz" -o "$tmp/nix.tar.xz"
  echo "$nix_sha256  $tmp/nix.tar.xz" | sha256sum -c - >/dev/null || die "checksum mismatch for $name.tar.xz"
  tar -xJf "$tmp/nix.tar.xz" -C "$tmp"
  mkdir -p /nix/store /nix/var/nix /etc/nix
  cp -a "$tmp/$name/store/." /nix/store/

  # Root without build users; flakes; the cache of the generations.
  cat >/etc/nix/nix.conf <<EOF
build-users-group =
extra-experimental-features = nix-command flakes
extra-substituters = $cache_url
extra-trusted-public-keys = $cache_key
max-substitution-jobs = 64
http-connections = 64
EOF
  # gVisor has no user namespaces for the build sandbox.
  if [[ $(uname -r) == *gvisor* ]]; then
    echo "sandbox = false" >>/etc/nix/nix.conf
  fi

  nix=$(find /nix/store -maxdepth 1 -name "*-nix-$nix_version" | head -n 1)
  [[ -n $nix ]] || die "the Nix release did not contain nix-$nix_version"
  "$nix/bin/nix-store" --load-db <"$tmp/$name/.reginfo"
  # A `nix profile` profile from the start: Home Manager then adds its packages with
  # `nix profile` too, where `nix-env -i` would build a derivation.
  "$nix/bin/nix" profile add "$nix"
  rm -rf "$tmp"
}

if ! command -v nix-store >/dev/null 2>&1; then
  install_nix
  took "Nix installed"
fi
nix_options=(--extra-experimental-features "nix-command flakes")

path=$generation
if [[ $generation != /nix/store/* ]]; then
  path=$(nix "${nix_options[@]}" eval --raw "$generation.outPath")
  took "evaluated $generation"
fi
[[ $path == /nix/store/*-home-manager-generation ]] || die "not a Home Manager generation: $path"

say "downloading $path"
state=${XDG_STATE_HOME:-$HOME/.local/state}/home-manager
mkdir -p "$state" "${XDG_STATE_HOME:-$HOME/.local/state}/nix/profiles"
# Downloads only. Rooted until activation registers the generation.
nix-store --realise "$path" --add-root "$state/bootstrap-root" \
  --option extra-substituters "$cache_url" --option extra-trusted-public-keys "$cache_key" >/dev/null ||
  die "$path is not in $cache_url: CI builds and pushes every commit of main and of a pull request"
took "downloaded"

HOME_MANAGER_BACKUP_EXT=backup "$path/activate"
took "activated"
say "done in $(($(date +%s) - started)) s"
