#!/usr/bin/env bash
# Puts this account on a Home Manager generation that CI already built: installs Nix when
# it is missing, downloads the generation from the binary cache and activates it. Nothing
# is evaluated and nothing is built, so it also works where Nix cannot build (gVisor).
#
#   curl -fsSL https://raw.githubusercontent.com/nothumancode/home/main/bootstrap.sh | bash
#   curl -fsSL .../bootstrap.sh | bash -s -- --rev <commit>
#
# Run it again (or `hm-bootstrap`) to move to the newest generation. See --help and the
# README. Written for bash 3.2, so it also runs with the bash of macOS.
set -euo pipefail

repo=${HM_REPO:-nothumancode/home}
generations=${HM_GENERATIONS_URL:-https://raw.githubusercontent.com/$repo/generations}
cache_url=https://thehuman.cachix.org
cache_key=thehuman.cachix.org-1:5e++Y7TlcHLBOmHnqv1bmgUp0QuFJn+XCzN/V0Y5/6w=

# The Nix installed when the machine has none: the official binary release.
nix_version=2.36.0
nix_sha256() {
  case "$1" in
    x86_64-linux) echo c4d1aed088f62aa729823cffa3269e880de6ce6102fecb8909f2821eedb2f2eb ;;
    aarch64-linux) echo ee696971de946d311699f6dd639cccc8c6734aec9a061b8e205de0ce6515e5ae ;;
  esac
}

usage() {
  cat <<EOF
Usage: bootstrap.sh [options]

Activates a prebuilt Home Manager generation for this account.

  --profile NAME   profile to activate (default: agent-\$USER; see the README for the list)
  --tier TIER      agent (default), lazy or full: shorthand for --profile TIER-\$USER
  --rev COMMIT     generation of that commit of $repo instead of the latest of main
  --path PATH      activate this store path; skips the lookup
  --build          evaluate and build for this account instead of downloading a prebuilt
                   generation: for accounts without a profile. Needs a Nix that can build.
  --flake REF      flake to build from with --build (default: github:${repo}[/COMMIT])
  --no-activate    download (or build) only and print the store path
  --warm           after activation, run hm-warm: download what the agents would fetch on
                   their first start (for images and snapshots)
  -h, --help       this text

Environment: DOPPLER_TOKEN, when set, lets activation log gh in from Doppler.
EOF
}

say() { printf 'bootstrap: %s\n' "$*" >&2; }
die() {
  local line
  for line in "$@"; do
    say "$line"
  done
  exit 1
}

profile="" tier=agent rev="" path="" build=false flake="" activate=true warm=false
while (($#)); do
  case "$1" in
    --profile | --tier | --rev | --path | --flake)
      (($# > 1)) || die "$1 needs a value"
      case "$1" in
        --profile) profile=$2 ;;
        --tier) tier=$2 ;;
        --rev) rev=$2 ;;
        --path) path=$2 ;;
        --flake) flake=$2 ;;
      esac
      shift
      ;;
    --build) build=true ;;
    --no-activate) activate=false ;;
    --warm) warm=true ;;
    -h | --help)
      usage
      exit 0
      ;;
    *) die "unknown option $1 (see --help)" ;;
  esac
  shift
done
case "$tier" in agent | lazy | full) ;; *) die "--tier is agent, lazy or full" ;; esac

started=$(date +%s)
step_started=$started
# Prints how long the step that just ended took.
took() {
  local now
  now=$(date +%s)
  say "$1 ($((now - step_started)) s)"
  step_started=$now
}

# --- Who and where --------------------------------------------------------------------

case "$(uname -s)-$(uname -m)" in
  Linux-x86_64) system=x86_64-linux ;;
  Linux-aarch64 | Linux-arm64) system=aarch64-linux ;;
  Darwin-arm64) system=aarch64-darwin ;;
  *) die "unsupported system $(uname -s) $(uname -m)" ;;
esac

# Containers often start commands with neither set (Cloudflare passes only PATH).
USER=${USER:-$(id -un)}
if [[ -z ${HOME:-} ]]; then
  HOME=$(eval "printf %s ~$USER")
fi
export USER HOME

if [[ -z $profile ]]; then
  profile=$tier-$USER
  # Vercel Sandbox: the account is `ubuntu`, but its home is /vercel.
  if [[ $USER == ubuntu && $HOME == /vercel ]]; then
    profile=$tier-vercel
  fi
fi

as_root() {
  if [[ $(id -u) == 0 ]]; then
    "$@"
  elif command -v sudo >/dev/null 2>&1; then
    sudo "$@"
  else
    die "need root or sudo to run: $*"
  fi
}

# --- Nix ------------------------------------------------------------------------------

find_nix() {
  local dir
  for dir in /nix/var/nix/profiles/default/bin "$HOME/.nix-profile/bin"; do
    if [[ -x $dir/nix-store ]]; then
      PATH=$dir:$PATH
    fi
  done
  command -v nix-store >/dev/null 2>&1
}

# Unpacks the official binary release into /nix, as root or as the owner of /nix
# (single-user, no daemon, no build users). No installer runs and nothing is built: the
# installers build a profile, which fails under gVisor.
install_nix() {
  [[ $system != *-darwin ]] || die "Nix is not installed. On macOS install it first:" \
    "  curl -fsSL https://install.determinate.systems/nix | sh -s -- install"

  local missing="" tool
  for tool in curl tar xz sha256sum; do
    command -v "$tool" >/dev/null 2>&1 || missing="$missing $tool"
  done
  if [[ -n $missing ]]; then
    command -v apt-get >/dev/null 2>&1 || die "install these first:$missing"
    say "installing$missing with apt-get"
    as_root env DEBIAN_FRONTEND=noninteractive apt-get update -qq >/dev/null
    as_root env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends \
      curl ca-certificates xz-utils tar coreutils >/dev/null
  fi

  local name=nix-$nix_version-$system tmp
  tmp=$(mktemp -d)
  say "installing Nix $nix_version"
  curl -fsSL --retry 3 "https://releases.nixos.org/nix/nix-$nix_version/$name.tar.xz" -o "$tmp/nix.tar.xz"
  echo "$(nix_sha256 "$system")  $tmp/nix.tar.xz" | sha256sum -c - >/dev/null ||
    die "checksum mismatch for $name.tar.xz"
  tar -xJf "$tmp/nix.tar.xz" -C "$tmp"

  if [[ ! -w /nix ]]; then
    as_root install -d -m 0755 -o "$(id -u)" -g "$(id -g)" /nix
  fi
  mkdir -p /nix/store /nix/var/nix
  cp -a "$tmp/$name/store/." /nix/store/

  # Root without build users; flakes for `nix profile`; the cache of the generations.
  local conf="build-users-group =
extra-experimental-features = nix-command flakes
extra-substituters = $cache_url
extra-trusted-public-keys = $cache_key
max-substitution-jobs = 64
http-connections = 64"
  # gVisor has no user namespaces for the build sandbox.
  if [[ $(uname -r) == *gvisor* ]]; then
    conf="$conf
sandbox = false"
  fi
  as_root mkdir -p /etc/nix
  printf '%s\n' "$conf" | as_root tee /etc/nix/nix.conf >/dev/null

  local nix
  nix=$(find /nix/store -maxdepth 1 -name "*-nix-$nix_version" | head -n 1)
  [[ -n $nix ]] || die "the Nix release did not contain nix-$nix_version"
  "$nix/bin/nix-store" --load-db <"$tmp/$name/.reginfo"
  # A `nix profile` profile from the start: Home Manager then adds its packages with
  # `nix profile` too, where `nix-env -i` would build a derivation.
  "$nix/bin/nix" profile add "$nix"
  rm -rf "$tmp"
  find_nix || die "Nix was installed but nix-store is not in $HOME/.nix-profile/bin"
}

if ! find_nix; then
  install_nix
  took "Nix installed"
fi
nix_options=(--extra-experimental-features "nix-command flakes")
# Whoever can write the store may name the cache itself; anyone else needs it trusted in
# the daemon's configuration (AGENTS.md).
cache_options=(--option extra-substituters "$cache_url" --option extra-trusted-public-keys "$cache_key")

# --- The generation -------------------------------------------------------------------

if [[ $build == true ]]; then
  [[ -z $path ]] || die "--build and --path exclude each other"
  flake=${flake:-github:$repo${rev:+/$rev}}
  say "building the $tier tier for $USER ($HOME) from $flake"
  wrapper=$(mktemp -d)
  cat >"$wrapper/flake.nix" <<EOF
{
  inputs.home.url = "$flake";
  outputs =
    { home, ... }:
    {
      packages.$system.default =
        (home.lib.mkHome {
          system = "$system";
          username = "$USER";
          homeDirectory = "$HOME";
          tier = "$tier";
        }).activationPackage;
    };
}
EOF
  path=$(nix "${nix_options[@]}" "${cache_options[@]}" build --no-link --print-out-paths "path:$wrapper")
  rm -rf "$wrapper"
  took "built $path"
else
  if [[ -z $path ]]; then
    if [[ -n $rev ]]; then
      pointer=$generations/by-rev/$rev/$system/$profile
    else
      pointer=$generations/latest/$system/$profile
    fi
    path=$(curl -fsSL --retry 3 "$pointer" 2>/dev/null | head -n 1) ||
      die "no prebuilt generation at $pointer." \
        "Profiles exist per account (README); for any other account use --build."
    say "$profile for $system"
  fi
  case "$path" in
    /nix/store/*-home-manager-generation) ;;
    *) die "not a Home Manager generation: $path" ;;
  esac
  say "downloading $path"
  state=${XDG_STATE_HOME:-$HOME/.local/state}/home-manager
  mkdir -p "$state"
  # Rooted until activation registers the generation; replaced by the next run.
  if ! nix-store --realise "$path" --add-root "$state/bootstrap-root" "${cache_options[@]}" \
    >/dev/null 2>"$state/bootstrap.log"; then
    tail -n 20 "$state/bootstrap.log" >&2
    die "could not download $path." \
      "If Nix ignored the cache as untrusted, add $cache_url to trusted-substituters and" \
      "$cache_key to trusted-public-keys in /etc/nix/nix.conf, then restart the Nix daemon."
  fi
  took "downloaded"
fi

if [[ $activate == false ]]; then
  printf '%s\n' "$path"
  exit 0
fi

# --- Activation -----------------------------------------------------------------------

mkdir -p "${XDG_STATE_HOME:-$HOME/.local/state}/nix/profiles"
# An account without a profile gets a `nix profile` one (see install_nix).
if [[ ! -e $HOME/.nix-profile/manifest.json && ! -e $HOME/.nix-profile/manifest.nix ]]; then
  nix "${nix_options[@]}" profile add "$path/home-path"
fi
HOME_MANAGER_BACKUP_EXT=${HOME_MANAGER_BACKUP_EXT:-backup} "$path/activate"
took "activated"

if [[ $warm == true ]]; then
  "$HOME/.nix-profile/bin/hm-warm"
  took "warmed"
fi

say "done in $(($(date +%s) - started)) s. For commands started without a login shell:"
say "  export PATH=\"$HOME/.nix-profile/bin:\$PATH\""
