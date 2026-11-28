{
  description = "Home Manager configuration for workstations, servers and agent sandboxes";

  inputs = {
    nixpkgs.url = "https://channels.nixos.org/nixpkgs-unstable/nixexprs.tar.xz";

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
    twg = {
      url = "github:thehumanworks/twg-nix";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };
    kbtd = {
      url = "github:thehumanworks/kbtd";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    jiradiff = {
      url = "github:thehumanworks/jiradiff";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    brain = {
      url = "github:thehumanworks/brain";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };
    doppler = {
      url = "github:thehumanworks/doppler-nix";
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

      # Systems with a Home Manager configuration. Each one is built by a native CI runner.
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];
      eachSystem = lib.genAttrs systems;

      remoteFlake = "github:nothumancode/home";
      cachixConfig = {
        substituters = [
          "https://thehuman.cachix.org"
          "https://nixpkgs-python.cachix.org"
        ];
        publicKeys = [
          "thehuman.cachix.org-1:5e++Y7TlcHLBOmHnqv1bmgUp0QuFJn+XCzN/V0Y5/6w="
          "nixpkgs-python.cachix.org-1:hxjI7pFxTyuTHn2NkvWCrAUcNZLNS3ZAvfYNuYifcEU="
        ];
      };

      # Unfree packages allowed by name; home.nix mirrors the list for impure nixpkgs use.
      unfreePackages = [
        "claude-code"
        "twg"
      ];

      # One nixpkgs instance per system for every output.
      pkgsFor = eachSystem (
        system:
        import nixpkgs {
          inherit system;
          config = {
            allowUnfreePredicate = pkg: builtins.elem (lib.getName pkg) unfreePackages;
            # doppler-nix marks its scripts Linux-only, but they run on macOS (its
            # util-linux has flock). nixpkgs has no per-package switch for this; CI builds
            # every macOS profile, so a package that really cannot build there still fails.
            allowUnsupportedSystem = lib.hasSuffix "-darwin" system;
          };
        }
      );

      # A Home Manager generation is built for one system, one account and one tier:
      #   agent  the coding agents, their secrets and the command-line tools they call, for
      #          sandboxes, containers and servers
      #   lazy   agent, but Claude Code, Codex, Pi and bun are downloaded the first time
      #          they run: the smallest start for a sandbox that uses one agent
      #   full   agent plus the workstation: Neovim, devenv, nh, Nix tooling, services
      # Other accounts call `lib.mkHome` from their own flake (see README).
      mkHome =
        {
          system,
          username,
          homeDirectory,
          tier ? "agent",
          # Name of this configuration in this flake's `homeConfigurations`, when it has
          # one: hm-switch passes it to nh.
          flakeConfiguration ? null,
          modules ? [ ],
        }:
        assert lib.assertOneOf "tier" tier [
          "agent"
          "lazy"
          "full"
        ];
        home-manager.lib.homeManagerConfiguration {
          pkgs = pkgsFor.${system};
          modules = [
            ./home.nix
            { home = { inherit username homeDirectory; }; }
          ]
          ++ modules;
          extraSpecialArgs = {
            inherit
              cachixConfig
              flakeConfiguration
              inputs
              remoteFlake
              tier
              unfreePackages
              ;
          };
        };

      # The generations CI builds, pushes to the cache and publishes (see README). The
      # name is `<tier>-<account>`; bootstrap.sh picks `agent-$USER` unless told otherwise.
      profiles =
        system:
        if lib.hasSuffix "-darwin" system then
          {
            full-tomas = {
              username = "tomas";
              homeDirectory = "/Users/tomas";
              tier = "full";
            };
            agent-tomas = {
              username = "tomas";
              homeDirectory = "/Users/tomas";
            };
          }
        else
          {
            full-rodat = {
              username = "rodat";
              homeDirectory = "/home/rodat";
              tier = "full";
            };
            agent-rodat = {
              username = "rodat";
              homeDirectory = "/home/rodat";
            };
            # Modal, Cloudflare, Colab and other containers that run as root.
            agent-root = {
              username = "root";
              homeDirectory = "/root";
            };
            lazy-root = {
              username = "root";
              homeDirectory = "/root";
              tier = "lazy";
            };
            # The workstation in a Modal sandbox (sandboxes/modal/home.py --tier full).
            full-root = {
              username = "root";
              homeDirectory = "/root";
              tier = "full";
            };
            # Vercel Sandbox's default account on its Ubuntu images.
            agent-vercel = {
              username = "ubuntu";
              homeDirectory = "/vercel";
            };
            lazy-vercel = {
              username = "ubuntu";
              homeDirectory = "/vercel";
              tier = "lazy";
            };
          };

      homes = eachSystem (
        system:
        lib.mapAttrs (
          name: profile:
          mkHome (
            profile
            // {
              inherit system;
              flakeConfiguration = name;
            }
          )
        ) (profiles system)
      );

      # The profile `home-manager switch --flake`, `nh home switch` and `nix run` select
      # for an account ($USER): the workstation where there is one, the agent tier otherwise.
      profileOfUser =
        system:
        lib.mapAttrs' (
          name: profile:
          lib.nameValuePair profile.username (
            if profiles system ? "full-${profile.username}" then "full-${profile.username}" else name
          )
        ) (profiles system);

      # The single formatter behind `nix fmt`, hm-fmt, hm-check and checks.style.
      treefmtFor =
        pkgs:
        pkgs.nixfmt-tree.override {
          runtimeInputs = with pkgs; [
            deadnix
            shfmt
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
              shfmt = {
                command = "shfmt";
                options = [
                  "--write"
                  "--indent"
                  "2"
                  "--case-indent"
                ];
                includes = [ "*.sh" ];
              };
              stylua = {
                command = "stylua";
                options = [ "--no-editorconfig" ];
                includes = [ "*.lua" ];
              };
            };
          };
        };

      # `nix run <flake>`: switch $USER to this exact flake revision (no checkout needed).
      # It evaluates and builds on the machine; bootstrap.sh is the fast path for machines
      # that only need a generation CI already built.
      hmRemoteSwitchFor =
        system:
        let
          pkgs = pkgsFor.${system};
        in
        pkgs.writeShellApplication {
          name = "hm-remote-switch";
          runtimeInputs = [
            pkgs.coreutils
            pkgs.nh
          ];
          text = ''
            export USER="''${USER:-$(id -un)}"

            # HM_PROFILE picks another profile of this system, e.g. agent-rodat.
            case "''${HM_PROFILE:-$USER}" in
            ${lib.concatStrings (
              lib.mapAttrsToList (name: profile: ''
                ${lib.escapeShellArg name}) configuration=${lib.escapeShellArg profile} ;;
              '') (profileOfUser system // lib.mapAttrs (name: _: name) (profiles system))
            )}
              *)
                echo "hm-remote-switch: no ${system} profile for ''${HM_PROFILE:-$USER}." >&2
                echo "Profiles: ${
                  toString (lib.attrNames homes.${system})
                }. Other accounts: see 'Another account' in the README." >&2
                exit 1
                ;;
            esac

            # Home Manager needs a Nix profile directory, and a fresh account has none
            # until its first nix-env/nix profile call.
            mkdir -p "''${XDG_STATE_HOME:-$HOME/.local/state}/nix/profiles"

            # Whoever can write the store (root, or the owner of a single-user install) can
            # trust the caches itself. Everyone else relies on /etc/nix (see AGENTS.md); Nix
            # warns and builds locally when they are not trusted there.
            caches="extra-substituters = ${toString cachixConfig.substituters}"
            if [[ -w /nix/var/nix/db ]]; then
              caches+=$'\n'"extra-trusted-public-keys = ${toString cachixConfig.publicKeys}"
            fi
            export NIX_CONFIG="''${NIX_CONFIG:-}"$'\n'"$caches"

            # Match hm-switch: native Nix progress unless the caller opts into rom.
            export NH_ROM="''${NH_ROM:-0}"
            exec nh home switch -b backup -c "$configuration" "path:${self}" "$@"
          '';
        };
    in
    {
      # `inputs.home.lib.mkHome { system; username; homeDirectory; tier; modules; }` builds
      # this configuration for another account.
      lib = { inherit mkHome; };

      formatter = eachSystem (system: treefmtFor pkgsFor.${system});

      devShells = eachSystem (
        system:
        let
          pkgs = pkgsFor.${system};
        in
        {
          default = pkgs.mkShellNoCC {
            packages = [
              (treefmtFor pkgs)
              pkgs.actionlint
              pkgs.shellcheck
              pkgs.statix
            ];
          };
        }
      );

      apps = eachSystem (system: {
        default = {
          type = "app";
          program = lib.getExe (hmRemoteSwitchFor system);
        };
      });

      # `nix build .#agent-root`: the activation package of each profile of this system.
      packages = eachSystem (system: lib.mapAttrs (_: hm: hm.activationPackage) homes.${system});

      checks = eachSystem (
        system:
        let
          pkgs = pkgsFor.${system};
          treefmt = treefmtFor pkgs;
          # The workstation profile of this system, for the Neovim test.
          workstation = lib.findFirst (name: (profiles system).${name}.tier or "agent" == "full") null (
            lib.attrNames (profiles system)
          );
        in
        self.packages.${system}
        // {
          style =
            pkgs.runCommand "style"
              {
                nativeBuildInputs = [
                  treefmt
                  pkgs.actionlint
                  pkgs.shellcheck
                  pkgs.statix
                ];
                src = lib.fileset.toSource {
                  root = ./.;
                  fileset = lib.fileset.unions [
                    ./flake.nix
                    ./home.nix
                    ./bootstrap.sh
                    ./modules
                    ./sandboxes
                    ./.github
                  ];
                };
              }
              ''
                cp -r "$src" tree
                chmod -R u+w tree
                cd tree
                HOME="$TMPDIR" treefmt --ci --tree-root .
                statix check .
                actionlint .github/workflows/*.yml
                shellcheck bootstrap.sh sandboxes/*.sh sandboxes/*/*.sh
                touch "$out"
              '';
          remote-switch = hmRemoteSwitchFor system;
        }
        // lib.optionalAttrs (workstation != null) {
          # Starts the generated Neovim configuration headless and runs modules/neovim/test.lua.
          neovim =
            let
              hm = homes.${system}.${workstation}.config;
            in
            pkgs.runCommand "neovim"
              {
                nativeBuildInputs = [
                  hm.programs.neovim.finalPackage
                  pkgs.git
                ];
              }
              ''
                export HOME="$TMPDIR/home" XDG_CONFIG_HOME=${hm.home-files}/.config
                export XDG_DATA_HOME="$TMPDIR/data" XDG_STATE_HOME="$TMPDIR/state" XDG_CACHE_HOME="$TMPDIR/cache"
                mkdir -p "$HOME" "$XDG_DATA_HOME/nvim"
                ln -s ${hm.home-files}/.local/share/nvim/site "$XDG_DATA_HOME/nvim/site"
                export NVIM_TEST_PROJECT="$TMPDIR/project"
                git init -q "$NVIM_TEST_PROJECT"
                cd "$NVIM_TEST_PROJECT"
                nvim --headless -c 'lua vim.schedule(function() local ok, err = xpcall(dofile, debug.traceback, "${./modules/neovim/test.lua}"); if not ok then io.stderr:write(err .. "\n") end; vim.cmd(ok and "qa!" or "cquit 1") end)'
                # The light theme chosen by the test must survive a restart.
                nvim --headless -c 'lua if vim.o.background ~= "light" or vim.api.nvim_get_hl(0, { name = "Normal" }).bg ~= 0xffffff then vim.cmd("cquit 1") end' -c 'qa!'
                touch "$out"
              '';
        }
      );

      # `home-manager switch --flake`, `nh home switch [-c PROFILE]` and `nix run` find
      # `homeConfigurations` here for the system they run on: every profile by name, and
      # the account's own profile under the account name ($USER).
      legacyPackages = eachSystem (system: {
        homeConfigurations =
          homes.${system} // lib.mapAttrs (_: profile: homes.${system}.${profile}) (profileOfUser system);
      });
    };
}
