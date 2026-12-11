{
  description = "Home Manager configuration of tomas";

  inputs.home-manager.url = "github:nix-community/home-manager";
  inputs.home-manager.inputs.nixpkgs.follows = "nixpkgs";

  inputs.catppuccin.url = "github:catppuccin/nix";
  inputs.catppuccin.inputs.nixpkgs.follows = "nixpkgs";

  inputs.llm-agents.url = "github:numtide/llm-agents.nix";
  inputs.llm-agents.inputs.nixpkgs.follows = "nixpkgs";

  inputs.nixvim.url = "github:nix-community/nixvim";
  inputs.nixvim.inputs.nixpkgs.follows = "nixpkgs";

  outputs =
    inputs@{ nixpkgs, home-manager, ... }:
    {
      # nh picks homeConfigurations.<user>, so the name must match the login name.
      homeConfigurations."tomas" = home-manager.lib.homeManagerConfiguration {
        pkgs = nixpkgs.legacyPackages."aarch64-darwin";

        modules = [
          inputs.catppuccin.homeModules.catppuccin
          inputs.nixvim.homeModules.nixvim
          ./home.nix
        ];

        extraSpecialArgs = { inherit inputs; };
      };
    };
}
