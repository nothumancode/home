{
  description = "Home Manager configuration for workstations and servers";

  inputs.nixpkgs.url = "https://channels.nixos.org/nixpkgs-unstable/nixexprs.tar.xz";

  inputs = {
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nix-index-database = {
      url = "github:nix-community/nix-index-database";
      inputs.nixpkgs.follows = "nixpkgs";
    };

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
      self,
      nixpkgs,
      home-manager,
      ...
    }:
    let
      inherit (nixpkgs) lib;
      system = "x86_64-linux";

      # Unfree packages allowed by name; home.nix mirrors the list for impure nixpkgs use.
      unfreePackages = [ "claude-code" ];

      pkgs = import nixpkgs {
        inherit system;
        config.allowUnfreePredicate = pkg: builtins.elem (lib.getName pkg) unfreePackages;
      };

      hm = home-manager.lib.homeManagerConfiguration {
        inherit pkgs;
        modules = [ ./home.nix ];
        extraSpecialArgs = { inherit inputs unfreePackages; };
      };
    in
    {
      # The single formatter behind `nix fmt` and checks.style.
      formatter.${system} = pkgs.nixfmt-tree.override {
        runtimeInputs = with pkgs; [
          deadnix
          stylua
        ];
        settings = {
          on-unmatched = "debug";
          formatter = {
            deadnix = {
              command = "deadnix";
              options = [ "--edit" ];
              includes = [ "*.nix" ];
            };
            stylua = {
              command = "stylua";
              options = [ "--no-editorconfig" ];
              includes = [ "*.lua" ];
            };
          };
        };
      };

      # `nix build .#rodat`: the activation package.
      packages.${system}.rodat = hm.activationPackage;

      checks.${system} = self.packages.${system} // {
        style =
          pkgs.runCommand "style"
            {
              nativeBuildInputs = [
                self.formatter.${system}
                pkgs.actionlint
                pkgs.statix
              ];
            }
            ''
              cp -r ${self} tree
              chmod -R u+w tree
              cd tree
              HOME="$TMPDIR" treefmt --ci --tree-root .
              statix check .
              actionlint .github/workflows/*.yml
              touch "$out"
            '';
      };

      # `home-manager switch --flake` and `nh home switch` find the configuration here
      # by account name ($USER).
      legacyPackages.${system}.homeConfigurations.rodat = hm;
    };
}
