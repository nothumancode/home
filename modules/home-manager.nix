{ pkgs, lib, ... }:

let
  rebuild = pkgs.writeShellApplication {
    name = "rebuild";
    text = ''
      ${lib.getExe pkgs.home-manager} switch \
        --flake "''${HOME}/.config/home-manager" \
        -b backup
    '';
  };
in
{
  home.packages = [
    rebuild
  ];
}
