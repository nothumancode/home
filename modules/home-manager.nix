{ pkgs, ... }:
let
  inherit (pkgs) lib;
  rebuildScript = pkgs.writeShellApplication {
    name = "rebuild";
    runtimeInputs = [ pkgs.home-manager ];
    text = ''
      ${lib.getExe pkgs.home-manager} switch -b backup --flake ~/.config/home-manager#rodat
    '';
  };
in
{
  home.packages = [
    rebuildScript
  ];
}
