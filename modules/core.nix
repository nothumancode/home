{ pkgs, ... }:
{
  home.packages = [
    pkgs.coreutils
    pkgs.lsd
    pkgs.fd
    pkgs.fzf
    pkgs.gawk
    pkgs.ripgrep
    pkgs.wl-clipboard
  ];
}
