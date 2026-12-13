{ lib, pkgs, ... }:
let
  inherit (pkgs.stdenv.hostPlatform) system isLinux;
  # Use the complete CLI bundle, including the code-mode host and sandbox helpers.
  # Refresh hashes from codex-package_SHA256SUMS on the rust-v<version> release.
  version = "0.177.4";
  targets = {
    aarch64-darwin = {
      target = "aarch64-apple-darwin";
      hash = "sha256-O96HlpJKJrp6QkrKdsc5Y0utSVUX1gW3EtvwocVlwyw=";
    };
    x86_64-linux = {
      target = "x86_64-unknown-linux-musl";
      hash = "sha256-VyPFHHFTLtSxT4QqE3ixZi7IkxZGE/Y5qmGmvbEySOk=";
    };
    aarch64-linux = {
      target = "aarch64-unknown-linux-musl";
      hash = "sha256-cI+lU68AuwztNpW01GFReicnSqlbsNRDEGHnH5YsD5Q=";
    };
  };
  release = targets.${system} or (throw "codex: no release binary for ${system}");

  codex = pkgs.stdenvNoCC.mkDerivation {
    pname = "codex";
    inherit version;
    src = pkgs.fetchurl {
      url = "https://github.com/openai/codex/releases/download/rust-v${version}/codex-package-${release.target}.tar.gz";
      inherit (release) hash;
    };

    # The Linux CLI is static, but some of its bundled helpers use glibc.
    nativeBuildInputs = lib.optional isLinux pkgs.autoPatchelfHook;
    # The bundled ARM64 Linux ripgrep needs libgcc_s.so.1.
    buildInputs = lib.optional (system == "aarch64-linux") pkgs.stdenv.cc.cc.lib;
    dontUnpack = true;
    dontBuild = true;
    dontStrip = true;
    dontFixup = !isLinux; # Preserve upstream macOS signatures.
    installPhase = ''
      mkdir -p "$out"
      tar -xzf "$src" -C "$out"
    '';
    meta.mainProgram = "codex";
  };
in
{
  programs.codex = {
    enable = true;
    package = codex;
    enableMcpIntegration = true;
    mutableSettings = true;
  };
}
