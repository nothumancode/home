{
  flake.modules.homeManager.git = ./git.nix;
  perSystem = { config, pkgs, ... }: {
    packages.git = import ./package.nix pkgs;
    checks.git-standalone = pkgs.runCommand "test-git-standalone" { } ''
      export HOME="$TMPDIR/home"
      mkdir -p "$HOME"
      bin=${config.packages.git}/bin
      test "$("$bin/git" config init.defaultBranch)" = main
      test "$("$bin/git" config alias.dft)" = difftool
      touch "$out"
    '';
  };
}
