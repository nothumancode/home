{
  description = "Home Manager configuration for workstations and servers";

  inputs.nixpkgs.url = "https://channels.nixos.org/nixpkgs-unstable/nixexprs.tar.xz";

  inputs = {
    flake-parts.url = "github:hercules-ci/flake-parts";
    flake-parts.inputs.nixpkgs-lib.follows = "nixpkgs";

    import-tree.url = "github:vic/import-tree";
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nix-index-database = {
      url = "github:nix-community/nix-index-database";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # A shared upstream agent pin for all three workstation features.
    llm-agents.url = "github:numtide/llm-agents.nix";
    llm-agents.inputs.nixpkgs.follows = "nixpkgs";

    # Our own flakes build against this nixpkgs, so the profile carries one runtime
    # stack instead of one per input. CI builds them and pushes to the thehuman cache.
    wit = {
      url = "github:thehumanworks/wit";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    capnshell = {
      url = "github:thehumanworks/capnshell";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    kbtd = {
      url = "github:thehumanworks/kbtd";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    brain = {
      url = "github:thehumanworks/brain";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };
  };

  outputs =
    inputs@{
      flake-parts,
      import-tree,
      home-manager,
      ...
    }:
    flake-parts.lib.mkFlake { inherit inputs; } (
      { config, ... }: {
        systems = [
          "x86_64-linux"
          "aarch64-linux"
        ];
        imports = [
          flake-parts.flakeModules.modules
          home-manager.flakeModules.home-manager
          (import-tree.filter (path: builtins.baseNameOf path == "aspect.nix") ./modules)
        ];
        # Compatibility for consumers using Home Manager's conventional output name.
        flake.homeModules = config.flake.modules.homeManager;
      }
    );
}
