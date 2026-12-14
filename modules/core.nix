{ lib, pkgs, ... }:
let
  # On macOS, probing Linux ACL, SELinux and SMACK attributes can block on
  # protected folders in Rex. Use lsd's existing fallback for those attributes.
  lsd =
    if pkgs.stdenv.hostPlatform.isDarwin then
      pkgs.lsd.overrideAttrs (old: {
        postPatch = (old.postPatch or "") + ''
          substituteInPlace src/meta/access_control.rs \
            --replace-fail '#[cfg(unix)]' '#[cfg(target_os = "linux")]' \
            --replace-fail '#[cfg(not(unix))]' '#[cfg(not(target_os = "linux"))]'
        '';
      })
    else
      pkgs.lsd;

  # Use post-quantum keys by default until nixpkgs catches up.
  age =
    if lib.versionOlder pkgs.age.version "1.4.0" then
      pkgs.age.overrideAttrs {
        version = "1.4.0";
        src = pkgs.fetchFromGitHub {
          owner = "FiloSottile";
          repo = "age";
          tag = "v1.4.0";
          hash = "sha256-nigbTdhVWlG9Hc6zuMg2Fdxub3AxMul9YIlV1yGhKtA=";
        };
      }
    else
      pkgs.age;
in
{
  home.packages = [
    # dev tooling
    age
    pkgs.coreutils
    pkgs.doppler
    lsd
    pkgs.fd
    pkgs.fzf
    pkgs.gawk
    pkgs.google-cloud-sdk
    pkgs.ripgrep

    # language runtimes
    pkgs.nodejs_24
    pkgs.python313
  ];
}
