{
  description = "Workstation command-line packages";
  inputs = {
    nixpkgs.url = "https://channels.nixos.org/nixpkgs-unstable/nixexprs.tar.xz";
    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };
    kbtd = {
      url = "github:thehumanworks/kbtd";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    wit = {
      url = "github:thehumanworks/wit";
      inputs.nixpkgs.follows = "nixpkgs";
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
        flake.homeModules.default = config.flake.modules.homeManager.packages;
        perSystem = { config, ... }: {
          packages.default = config.packages.packages;
          devShells.default = config.devShells.packages;
        };
      }
    );
}
