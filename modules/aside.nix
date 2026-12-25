# Aside, an agentic browser, and its CLI (`aside exec`, `aside repl`, `aside mcp`).
# macOS only: there is no Linux browser.
{
  lib,
  pkgs,
  ...
}:
let
  appVersion = "2.0.2651.161";
  cliVersion = "2.26.1222.1922";

  dmg = pkgs.fetchurl {
    url = "https://releases.aside.com/dev-updater/Aside-${appVersion}-arm64.dmg";
    hash = "sha256-Ix8Nkk7G5mKqSAgA2ZIJY211dkOm8lNGhfGaZrMX2bM=";
  };

  cli = pkgs.stdenvNoCC.mkDerivation {
    pname = "aside-cli";
    version = cliVersion;
    src = pkgs.fetchurl {
      url = "https://releases.aside.com/cli/AsideCLI-darwin-arm64-${cliVersion}.zip";
      hash = "sha256-5Xtp1FgyeePADkxqg9gjIRX7uSOAWG0jxEJLCaU9TWs=";
    };
    nativeBuildInputs = [ pkgs.unzip ];
    dontUnpack = true;
    dontBuild = true;
    dontFixup = true; # Preserve the upstream signature.
    installPhase = ''
      mkdir -p "$out/libexec" "$out/bin"
      unzip -q "$src" -d "$out/libexec"
      ln -s "$out/libexec/Aside CLI.app/Contents/MacOS/aside" "$out/bin/aside"
    '';
    meta.mainProgram = "aside";
  };
in
{
  config = lib.mkIf (pkgs.stdenv.hostPlatform.system == "aarch64-darwin") {
    home.packages = [ cli ];

    # Install the app only when it is missing, then leave it to Aside's own updater.
    # As a package, copyApps would put the pinned version back on every switch, and
    # Chromium profiles do not support downgrades.
    home.activation.installAside = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      if [[ ! -e /Applications/Aside.app ]]; then
        run ${pkgs.writeShellScript "install-aside" ''
          set -euo pipefail
          tmp="$(/usr/bin/mktemp -d)"
          staged="/Applications/.Aside.app.$$"
          cleanup() {
            /usr/bin/hdiutil detach -quiet "$tmp" 2>/dev/null || true
            /bin/rmdir "$tmp" 2>/dev/null || true
            /bin/rm -rf "$staged"
          }
          trap cleanup EXIT
          /usr/bin/hdiutil attach -quiet -nobrowse -readonly -mountpoint "$tmp" ${dmg}
          /usr/bin/ditto "$tmp/Aside.app" "$staged"
          /usr/bin/codesign --verify --deep --strict "$staged"
          /bin/mv "$staged" /Applications/Aside.app
        ''}
      fi
    '';
  };
}
