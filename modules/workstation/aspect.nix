{
  config,
  inputs,
  self,
  lib,
  ...
}:
let
  inherit (inputs) nixpkgs home-manager;
  aspects = config.flake.modules.homeManager;
  accounts = {
    rodat = "/home/rodat";
    cua = "/home/cua";
    root = "/root";
  };
  unfreePackages = [ "claude-code" ];
in
{
  flake.modules.homeManager.workstation =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      agents = self.packages.${pkgs.stdenv.hostPlatform.system};
      dopplerProject = "default";
      dopplerAgents = [
        "claude"
        "pi"
        "codex"
      ];

      # Only the personal workstation injects Doppler secrets, at launch (never activation).
      # That needs `doppler login` once per machine; without it the launcher says so.
      withDoppler =
        name:
        let
          package = agents.${name};
        in
        pkgs.writeShellApplication {
          inherit name;
          # Home Manager gates agent settings on the upstream version.
          passthru = { inherit (package) version; };
          runtimeInputs = [ pkgs.doppler ];
          text = ''
            if [ -z "''${DOPPLER_TOKEN:-}" ] && [ -z "$(doppler configure get token --plain 2>/dev/null)" ]; then
              echo "${name}: Doppler is not logged in on this machine, and ${name} gets its keys from Doppler (project ${dopplerProject}, config dev_${name}). Run 'doppler login', then ${name} again; 'logins' lists every login." >&2
            fi
            exec doppler run --project ${dopplerProject} --config dev_${name} -- ${lib.getExe package} "$@"
          '';
        };

      # `logins`: which of the per-machine logins are done, and the command for each missing
      # one. bootstrap.sh ends with it.
      logins = pkgs.writeShellApplication {
        name = "logins";
        runtimeInputs = [ pkgs.coreutils ];
        text = ''
          PATH=${config.home.profileDirectory}/bin:$PATH
          doppler_project=${dopplerProject}
          doppler_configs=${
            lib.escapeShellArg (lib.concatMapStringsSep " " (name: "dev_${name}") dopplerAgents)
          }
          pi=${lib.getExe agents.pi}
          codex=${lib.getExe agents.codex}
          ${builtins.readFile ./logins.sh}
        '';
      };
    in
    {
      # switches off 'man home-configuration.nix'
      manual.manpages.enable = false;

      imports = [
        inputs.wit.homeManagerModules.default
        inputs.capnshell.homeModules.default
        inputs.brain.homeManagerModules.default
        inputs.nix-index-database.homeModules.nix-index
        aspects.bash
        aspects.nix
        aspects.claude
        aspects.codex
        aspects.pi
        aspects.cli
        aspects.git
        aspects.home-manager
        aspects.neovim
        aspects.packages
      ];

      home = {
        stateVersion = "26.05";

        sessionPath = [ "$HOME/.local/bin" ];

        packages = [ logins ];

        sessionVariables = {
          EDITOR = "nvim";
          VISUAL = "nvim";
          PAGER = "less";
          LESS = "-FRX";
          NODE_USE_SYSTEM_CA = "1";
          UV_SYSTEM_CERTS = "true";
          NIX_SSL_CERT_FILE = "/usr/local/share/ca-certificates/zscaler-root.crt";
          # `home-manager switch -b backup` replaces a *.backup left by an earlier switch
          # instead of failing.
          HOME_MANAGER_BACKUP_OVERWRITE = "1";
        };
      };

      # Every Linux target is a non-NixOS one (WSL Ubuntu, Linux servers), all headless.
      targets.genericLinux = {
        enable = true;
        gpu.enable = false;
      };

      # Home Manager's default is every glibc locale (220 MiB). C.UTF-8 is built into glibc.
      i18n.glibcLocales = pkgs.glibcLocales.override {
        allLocales = false;
        locales = [
          "en_US.UTF-8/UTF-8"
          "en_GB.UTF-8/UTF-8"
        ];
      };

      xdg = {
        enable = true;
        # Mirror the flake unfree allowlist for ad-hoc nix-shell/impure commands.
        configFile."nixpkgs/config.nix".text = ''
          {
            allowUnfreePredicate =
              pkg: builtins.elem (pkg.pname or (builtins.parseDrvName pkg.name).name) [ ${
                lib.concatMapStringsSep " " builtins.toJSON unfreePackages
              } ];
          }
        '';
      };

      # Pin nixpkgs in the user flake registry so nix shell/run nixpkgs#... resolves
      # immediately against the locked store input.
      nix.registry.nixpkgs.flake = inputs.nixpkgs;

      # The peer daemon you reach every machine through (a systemd user service).
      services.cns = {
        enable = true;
        environment = {
          NODE_USE_SYSTEM_CA = "1";
          UV_SYSTEM_CERTS = "true";
        };
      };

      workstation.pi.enableLocalMcp = true;

      programs = {
        git.settings.user = {
          name = "Tomas Roda";
          email = "rodat.dev@proton.me";
        };

        claude-code.package = withDoppler "claude";
        pi-coding-agent.package = withDoppler "pi";
        codex.package = withDoppler "codex";

        # One installer for the whole home; do not overwrite mutable third-party hooks.
        brain = {
          enable = true;
          installHooks = true;
        };

        home-manager.enable = true;

        # Daily `nh clean user` (a missed run catches up at the next start: the timer is
        # Persistent). Rollback stays possible to the newest 10 generations whatever their
        # age, and to anything from the last 3 days; every direnv project keeps a root, so
        # project shells are never collected.
        nh = {
          enable = true;
          clean = {
            enable = true;
            dates = "daily";
            extraArgs = [
              "--keep"
              "10"
              "--keep-since"
              "3d"
              "--keep-one"
            ];
          };
        };

        # command-not-found names the package for a missing command; `, <cmd>` runs it once.
        nix-index.enable = true;
        nix-index-database.comma.enable = true;
      };
    };
  perSystem =
    { system, pkgs, ... }:
    let
      homes = lib.mapAttrs (
        username: homeDirectory:
        home-manager.lib.homeManagerConfiguration {
          inherit pkgs;
          modules = [
            aspects.workstation
            { home = { inherit username homeDirectory; }; }
          ];
        }
      ) accounts;
    in
    {
      _module.args.pkgs = import nixpkgs {
        inherit system;
        config.allowUnfreePredicate = pkg: builtins.elem (lib.getName pkg) unfreePackages;
      };
      # Keep the account/system lookup used by home-manager switch and nh.
      legacyPackages.homeConfigurations = homes;
      packages = lib.mapAttrs (_: home: home.activationPackage) homes;

    };
}
