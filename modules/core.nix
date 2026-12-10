{ pkgs, ... }:
{
  home.packages = [
    pkgs.coreutils
    pkgs.doppler
    pkgs.lsd
    pkgs.fd
    pkgs.fzf
    pkgs.gawk
    pkgs.nodejs_24
    pkgs.ripgrep
    pkgs.wl-clipboard
  ];
}
