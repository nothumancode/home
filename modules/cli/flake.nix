{
  description = "Interactive CLI toolset and Home Manager integrations";
  inputs = {
    nixpkgs.url = "https://channels.nixos.org/nixpkgs-unstable/nixexprs.tar.xz";
    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };
  };
  outputs =
    inputs@{ flake-parts, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } (
      { config, ... }: {
        imports = [
          flake-parts.flakeModules.modules
          ./aspect.nix
        ];
        systems = [
          "x86_64-linux"
          "aarch64-linux"
        ];
        flake.homeModules.default = config.flake.modules.homeManager.cli;
        perSystem = { config, ... }: {
          packages.default = config.packages.cli;
          devShells.default = config.devShells.cli;
        };
      }
    );
}
