{ lib, pkgs, ... }:
let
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
    pkgs.lsd
    pkgs.fd
    pkgs.fzf
    pkgs.gawk
    pkgs.ripgrep

    # language runtimes
    pkgs.nodejs_24
    pkgs.python313
  ];
}
