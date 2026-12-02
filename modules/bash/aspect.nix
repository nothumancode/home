{
  flake.modules.homeManager.bash = ./bash.nix;
  perSystem = { config, pkgs, ... }: {
    packages.bash = import ./package.nix pkgs;
    checks.bash-standalone = pkgs.runCommand "test-workstation-bash" { } ''
      export HOME="$TMPDIR/home"
      mkdir -p "$HOME"
      # Exercise the Bash flake itself, not a plain bashInteractive or the user's .bashrc.
      echo 'exit 99' > "$HOME/.bashrc"
      export WSL_DISTRO_NAME=fixture
      PATH="/mnt/c/fixture:$PATH" ${pkgs.lib.getExe config.packages.bash} -ic '
        set -eu
        test "$HISTSIZE" = 50000
        alias gs | grep -F "git status -sb"
        shopt -q globstar
        command -v git
        [[ ":$PATH:" != *:/mnt/c/fixture:* ]]
      '
      touch "$out"
    '';
  };
}
