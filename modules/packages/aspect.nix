{ inputs, ... }:
{
  flake.modules.homeManager.packages = import ./home.nix inputs;
  perSystem =
    { config, pkgs, ... }:
    let
      tools = import ./list.nix { inherit pkgs inputs; };
    in
    {
      packages.packages = pkgs.buildEnv {
        name = "workstation-packages";
        paths = tools;
        pathsToLink = [ "/bin" ];
      };
      devShells.packages = pkgs.mkShellNoCC { packages = tools; };
      checks.packages-standalone = pkgs.runCommand "test-packages-standalone" { } ''
        export HOME="$TMPDIR/home"
        mkdir -p "$HOME"
        bin=${config.packages.packages}/bin
        "$bin/python3" -c 'import sys; assert sys.version_info.major == 3'
        test -x "$bin/kbtd"
        test -x "$bin/wit"
        touch "$out"
      '';
    };
}
