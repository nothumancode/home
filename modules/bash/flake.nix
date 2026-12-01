{
  description = "Configured Bash — standalone and Home Manager";

  inputs = {
    nixpkgs.url = "https://channels.nixos.org/nixpkgs-unstable/nixexprs.tar.xz";
    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };
  };

  outputs =
    inputs@{ flake-parts, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      flake.homeModules.default = ./bash.nix;
      perSystem = { config, pkgs, ... }: {
        packages.default = import ./package.nix pkgs;
        checks.standalone = pkgs.runCommand "test-workstation-bash" { } ''
          export HOME="$TMPDIR/home"
          mkdir -p "$HOME"
          # Exercise the Bash flake itself, not a plain bashInteractive or the user's .bashrc.
          echo 'exit 99' > "$HOME/.bashrc"
          export WSL_DISTRO_NAME=fixture
          PATH="/mnt/c/fixture:$PATH" ${pkgs.lib.getExe config.packages.default} -ic '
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
    };
}
