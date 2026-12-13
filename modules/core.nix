{ pkgs, ... }:
{
  home.packages = [
    pkgs.caffeine
    pkgs.coreutils
    pkgs.doppler
    pkgs.lsd
    pkgs.fd
    pkgs.fzf
    pkgs.gawk
    pkgs.ripgrep
  ];
}
