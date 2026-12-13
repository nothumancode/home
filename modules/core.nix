{ pkgs, ... }:
{
  home.packages = [
    # dev tooling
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
