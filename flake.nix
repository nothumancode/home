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

    # Claude Code, Codex and Pi, updated daily upstream (modules/agents.nix).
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
      self,
      nixpkgs,
      home-manager,
      ...
    }:
    let
      inherit (nixpkgs) lib;
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      eachSystem = lib.genAttrs systems;

      accounts = {
        rodat = "/home/rodat";
        cua = "/home/cua";
        root = "/root";
      };

      # Unfree packages allowed by name; home.nix mirrors the list for impure nixpkgs use.
      unfreePackages = [ "claude-code" ];

      nixCaches = import ./modules/nix/caches.nix;

      pkgsFor = eachSystem (
        system:
        import nixpkgs {
          inherit system;
          config.allowUnfreePredicate = pkg: builtins.elem (lib.getName pkg) unfreePackages;
        }
      );

      homes = eachSystem (
        system:
        lib.mapAttrs (
          username: homeDirectory:
          home-manager.lib.homeManagerConfiguration {
            pkgs = pkgsFor.${system};
            modules = [
              ./home.nix
              { home = { inherit username homeDirectory; }; }
            ];
            extraSpecialArgs = { inherit inputs unfreePackages; };
          }
        ) accounts
      );
    in
    {
      # The single formatter behind `nix fmt` and checks.style.
      formatter = eachSystem (
        system:
        let
          pkgs = pkgsFor.${system};
        in
        pkgs.nixfmt-tree.override {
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
        }
      );

      # `nix build .#rodat`, `nix build .#cua`, or `nix run .#trust-caches`.
      packages = eachSystem (
        system:
        lib.mapAttrs (_: hm: hm.activationPackage) homes.${system}
        // {
          trust-caches = nixCaches.mkTrustCaches pkgsFor.${system};
        }
      );

      checks = eachSystem (
        system:
        let
          pkgs = pkgsFor.${system};
        in
        self.packages.${system}
        // {
          style =
            pkgs.runCommand "style"
              {
                nativeBuildInputs = [
                  self.formatter.${system}
                  pkgs.actionlint
                  pkgs.shellcheck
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
                shellcheck bootstrap.sh tests/bootstrap.sh
                # bootstrap.sh trusts the caches before Nix can evaluate anything, so it
                # carries its own copy of modules/nix/caches.nix.
                for line in ${
                  lib.escapeShellArgs [
                    ''substituters="${lib.concatStringsSep " " nixCaches.defaultUrls}"''
                    ''trusted_substituters="${lib.concatStringsSep " " nixCaches.trustedUrls}"''
                    ''trusted_public_keys="${lib.concatStringsSep " " nixCaches.publicKeys}"''
                  ]
                }; do
                  if ! grep -qxF -- "$line" bootstrap.sh; then
                    echo "bootstrap.sh differs from modules/nix/caches.nix; it should have the line: $line" >&2
                    exit 1
                  fi
                done
                touch "$out"
              '';
        }
      );

      # `home-manager switch --flake` and `nh home switch` find the configuration here
      # by system and account name ($USER).
      legacyPackages = eachSystem (system: {
        homeConfigurations = homes.${system};
      });
    };
}
