{
  description = "Home Manager configuration of tomas";

  inputs.home-manager.url = "github:nix-community/home-manager";
  inputs.home-manager.inputs.nixpkgs.follows = "nixpkgs";

  inputs.catppuccin.url = "github:catppuccin/nix";
  inputs.catppuccin.inputs.nixpkgs.follows = "nixpkgs";

  inputs.nixvim.url = "github:nix-community/nixvim";
  inputs.nixvim.inputs.nixpkgs.follows = "nixpkgs";

  inputs.brain.url = "github:thehumanworks/brain";
  inputs.brain.inputs.nixpkgs.follows = "nixpkgs";
  inputs.brain.inputs.home-manager.follows = "home-manager";

  inputs.tny.url = "github:thehumanworks/tny";
  inputs.tny.inputs.nixpkgs.follows = "nixpkgs";

  outputs =
    inputs@{ nixpkgs, home-manager, ... }:
    let
      mkHome =
        homeName: system:
        home-manager.lib.homeManagerConfiguration {
          pkgs = nixpkgs.legacyPackages.${system};
          modules = [
            inputs.brain.homeManagerModules.default
            inputs.catppuccin.homeModules.catppuccin
            inputs.nixvim.homeModules.nixvim
            ./home.nix
          ];
          extraSpecialArgs = { inherit homeName inputs; };
        };
    in
    {
      templates = import ./templates;

      homeConfigurations = builtins.mapAttrs mkHome {
        # Both Apple Silicon Macs use nh's default login-name lookup.
        tomas = "aarch64-darwin";
        "tomas@x86_64-linux" = "x86_64-linux";
        "tomas@aarch64-linux" = "aarch64-linux";
      };
    };
}
