{
  description = "Home Manager configuration of rodat";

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
    let
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};
    in
    {
      homeConfigurations."rodat" = home-manager.lib.homeManagerConfiguration {
        inherit pkgs;

        modules = [
          inputs.catppuccin.homeModules.catppuccin
          inputs.nixvim.homeModules.nixvim
          ./home.nix
        ];

        extraSpecialArgs = { inherit inputs; };
      };
    };
}
