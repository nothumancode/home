{
  flake.modules.homeManager.cli = ./cli.nix;
  perSystem =
    { config, pkgs, ... }:
    let
      tools = map (name: pkgs.${name}) (builtins.attrNames (import ./cli.nix).programs);
    in
    {
      packages.cli = pkgs.buildEnv {
        name = "workstation-cli";
        paths = tools;
        pathsToLink = [ "/bin" ];
      };
      devShells.cli = pkgs.mkShellNoCC { packages = tools; };
      checks.cli-standalone = pkgs.runCommand "test-cli-standalone" { } ''
        export HOME="$TMPDIR/home"
        mkdir -p "$HOME"
        bin=${config.packages.cli}/bin
        "$bin/tmux" -V
        "$bin/jq" -en 'true'
        touch "$out"
      '';
    };
}
