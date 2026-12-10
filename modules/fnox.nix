{ config, lib, pkgs, ... }:
let
  # Upstream's release binaries: newer than nixpkgs' fnox and only downloaded
  # and unpacked, never compiled. Linux uses the static musl builds, so no
  # patching is needed. To update, bump `version` and refresh every hash with:
  #   nix store prefetch-file https://github.com/jdx/fnox/releases/download/v<version>/fnox-<target>.tar.gz
  version = "1.52.0";
  targets = {
    x86_64-linux = {
      target = "x86_64-unknown-linux-musl";
      hash = "sha256-kRJSDKc/OhPtzf2C87E6S1s6en2uIwopOnKf4XZi2Rw=";
    };
    aarch64-linux = {
      target = "aarch64-unknown-linux-musl";
      hash = "sha256-xb2kcQkfVoFWSN/zLQ1wmoLifKXWyfXvoXQfych7ZDI=";
    };
    x86_64-darwin = {
      target = "x86_64-apple-darwin";
      hash = "sha256-N3DaAdwUVk+itG/ZiZWYczEqW9HxEw+HCKGJan5PKIg=";
    };
    aarch64-darwin = {
      target = "aarch64-apple-darwin";
      hash = "sha256-+Pus8qXpMsKETFYUTKIXSaFa3ZLURQXNG/U65uZ1hw8=";
    };
  };
  release =
    targets.${pkgs.stdenv.hostPlatform.system}
      or (throw "fnox: no release binary for ${pkgs.stdenv.hostPlatform.system}");

  fnox = pkgs.stdenvNoCC.mkDerivation {
    pname = "fnox";
    inherit version;
    src = pkgs.fetchurl {
      url = "https://github.com/jdx/fnox/releases/download/v${version}/fnox-${release.target}.tar.gz";
      inherit (release) hash;
    };
    sourceRoot = ".";
    dontConfigure = true;
    dontBuild = true;
    installPhase = ''
      install -Dm755 fnox $out/bin/fnox
    '';
    meta.mainProgram = "fnox";
  };
in
{
  # Home Manager's built-in module; the binary above replaces nixpkgs' build.
  programs.fnox = {
    enable = true;
    package = fnox;
    enableBashIntegration = true;
  };

  # Global config, kept in this repo as fnox-config.toml. Named fnox.toml here,
  # fnox would also load it as a project config and reject its [files]. Linked
  # out of the store so `fnox set` / `fnox reencrypt` can still write to it.
  xdg.configFile."fnox/config.toml".source =
    config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/.config/home-manager/fnox-config.toml";

  # Deploy every file under [files] in fnox-config.toml (currently ~/.npmrc) on
  # each switch, mode 0600. fnox leaves a file alone when its content already
  # matches. Runs after linkGeneration so the config link above exists, and
  # from / so no project fnox.toml is picked up. Decryption needs the
  # providers' credentials (e.g. gcloud ADC for gcp-kms); without them this
  # only warns, so a fresh machine can still switch. Rerun with
  # `fnox files write` once signed in.
  home.activation.fnoxFiles = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    if ! (cd / && run ${lib.getExe fnox} --non-interactive --no-daemon files write); then
      warnEcho "fnox: could not write [files]; run 'fnox files write' once its providers can decrypt"
    fi
  '';

  home.packages = [
    pkgs.age
    pkgs.doppler
  ];
}
