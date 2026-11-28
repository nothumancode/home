{
  cachixConfig,
  inputs,
  lib,
  pkgs,
  unfreePackages,
  ...
}:

let
  inherit (pkgs.stdenv.hostPlatform) isDarwin isLinux system;
in
{
  # switches off 'man home-configuration.nix'
  manual.manpages.enable = false;

  imports = [
    inputs.wit.homeManagerModules.default
    inputs.capnshell.homeModules.default
    inputs.twg.homeManagerModules.default
    inputs.brain.homeManagerModules.default
    inputs.doppler.homeManagerModules.default
    inputs.nix-index-database.homeModules.nix-index
    ./modules/bash.nix
    ./modules/brain.nix
    ./modules/claude-code.nix
    ./modules/codex.nix
    ./modules/dagu.nix
    ./modules/dev-tools.nix
    ./modules/direnv.nix
    ./modules/doppler.nix
    ./modules/first-use.nix
    ./modules/gh.nix
    ./modules/git.nix
    ./modules/jiradiff.nix
    ./modules/neovim.nix
    ./modules/nh.nix
    ./modules/pi-coding-agent.nix
    ./modules/tmux.nix
    ./modules/twg.nix
    ./modules/utilities.nix
    ./modules/wit.nix
  ];

  home = {
    stateVersion = "26.05";

    sessionPath = [ "$HOME/.local/bin" ];

    sessionVariables = {
      EDITOR = "nvim";
      VISUAL = "nvim";
      PAGER = "less";
      LESS = "-FRX";
      NODE_USE_SYSTEM_CA = "1";
      UV_SYSTEM_CERTS = "true";
    };
  };

  # Every Linux target is a non-NixOS one (WSL Ubuntu, Debian sandboxes), all headless.
  targets.genericLinux = lib.mkIf isLinux {
    enable = true;
    gpu.enable = false;
  };

  # Home Manager's default is every glibc locale (220 MiB). C.UTF-8 is built into glibc.
  i18n.glibcLocales = lib.mkIf isLinux (
    pkgs.glibcLocales.override {
      allLocales = false;
      locales = [
        "en_US.UTF-8/UTF-8"
        "en_GB.UTF-8/UTF-8"
      ];
    }
  );

  xdg = {
    enable = true;
    configFile = {
      # Mirror the flake unfree allowlist for ad-hoc nix-shell/impure commands.
      "nixpkgs/config.nix".text = ''
        {
          allowUnfreePredicate =
            pkg: builtins.elem (pkg.pname or (builtins.parseDrvName pkg.name).name) [ ${
              lib.concatMapStringsSep " " builtins.toJSON unfreePackages
            } ];
        }
      '';

      # Matching extra-trusted-substituters and extra-trusted-public-keys live in /etc/nix/nix.custom.conf.
      "nix/nix.conf".text = ''
        extra-substituters = ${builtins.concatStringsSep " " cachixConfig.substituters}
      '';
    };
  };

  # Pin nixpkgs in the user flake registry so nix shell/run nixpkgs#... resolves
  # immediately against the locked store input.
  nix.registry.nixpkgs.flake = inputs.nixpkgs;

  # The peer daemon you reach every machine through. A systemd or launchd service; a
  # sandbox has neither, so sandboxes/modal/home.py starts it there with `cns up`.
  services.cns = {
    enable = true;
    # One of capnshell's own tests ("a named shell session says whether a command has its
    # terminal") fails in the macOS build sandbox. Build it without its test phase there
    # until that is fixed in capnshell.
    package = lib.mkIf isDarwin (
      inputs.capnshell.packages.${system}.default.overrideAttrs { doCheck = false; }
    );
    environment = {
      NODE_USE_SYSTEM_CA = "1";
      UV_SYSTEM_CERTS = "true";
    };
  };

  programs = {
    home-manager.enable = true;

    # command-not-found names the package for a missing command; `, <cmd>` runs it once.
    nix-index.enable = true;
    nix-index-database.comma.enable = true;
  };
}
