pkgs:
pkgs.writeShellApplication {
  name = "rebuild";
  text = ''
    exec ${pkgs.lib.getExe pkgs.home-manager} switch \
      --flake "''${HOME}/.config/home-manager" \
      -b backup "$@"
  '';
}
