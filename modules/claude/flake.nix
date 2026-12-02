{
  description = "Claude Code CLI and optional Home Manager settings";

  inputs = {
    nixpkgs.url = "https://channels.nixos.org/nixpkgs-unstable/nixexprs.tar.xz";
    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };
    llm-agents = {
      url = "github:numtide/llm-agents.nix";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-parts.follows = "flake-parts";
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
        flake.homeModules.default = config.flake.modules.homeManager.claude;
        perSystem = { config, ... }: {
          packages.default = config.packages.claude;
        };
      }
    );
}
