{
  flake.modules.homeManager.home-manager = ./home-manager.nix;
  perSystem = { config, pkgs, ... }: {
    packages.rebuild = import ./package.nix pkgs;
    checks.rebuild-standalone = pkgs.runCommand "test-home-manager-standalone" { } ''
      export HOME="$TMPDIR/home"
      mkdir -p "$HOME"
      bin=${config.packages.rebuild}/bin
      "$bin/rebuild" --help > help
      grep -iq switch help
      touch "$out"
    '';
  };
}
