{
  cachixConfig,
  inputs,
  lib,
  pkgs,
  tier,
  unfreePackages,
  ...
}:

let
  # The workstation tier; the agent tier is everything outside the `full` blocks. The
  # `lazy` tier is the agent tier with the agents downloaded on first use (modules/lazy.nix).
  full = tier == "full";
  inherit (pkgs.stdenv.hostPlatform) isLinux;
in
{
  # switches off 'man home-configuration.nix'
  manual.manpages.enable = false;

  # Every profile: the coding agents, their secrets and the tools they call.
  imports = [
    inputs.wit.homeManagerModules.default
    inputs.doppler.homeManagerModules.default
    ./modules/bash.nix
    ./modules/claude-code.nix
    ./modules/codex.nix
    ./modules/doppler.nix
    ./modules/gh.nix
    ./modules/git.nix
    ./modules/lazy.nix
    ./modules/pi-coding-agent.nix
    ./modules/tmux.nix
    ./modules/utilities.nix
    ./modules/wit.nix
  ]
  # Workstations only. A sandbox downloads none of this (see README, "Profiles").
  ++ lib.optionals full [
    inputs.capnshell.homeModules.default
    inputs.twg.homeManagerModules.default
    inputs.brain.homeManagerModules.default
    inputs.nix-index-database.homeModules.nix-index
    ./modules/brain.nix
    ./modules/dagu.nix
    ./modules/dev-tools.nix
    ./modules/direnv.nix
    ./modules/jiradiff.nix
    ./modules/neovim.nix
    ./modules/nh.nix
    ./modules/twg.nix
    ./modules/workstation.nix
  ];

  home = {
    stateVersion = "26.05";

    sessionPath = [ "$HOME/.local/bin" ];

    sessionVariables = {
      PAGER = "less";
      LESS = "-FRX";
      NODE_USE_SYSTEM_CA = "1";
      UV_SYSTEM_CERTS = "true";
    }
    // lib.optionalAttrs full {
      EDITOR = "nvim";
      VISUAL = "nvim";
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

  # The agent tier has no user services, and its targets often have no systemd at all.
  systemd.user.enable = lib.mkIf (!full) false;

  # Manual pages of every package: workstations only.
  programs.man.enable = full;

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

  # Pin nixpkgs in the user flake registry so nix shell/run nixpkgs#... resolves against
  # the locked revision. A workstation keeps the source in its closure (210 MiB), so that
  # works at once and offline; the agent tier names the same tarball and fetches it on
  # first use.
  nix.registry.nixpkgs =
    if full then
      { flake = inputs.nixpkgs; }
    else
      {
        to = {
          inherit ((lib.importJSON ./flake.lock).nodes.nixpkgs.locked) type url narHash;
        };
      };

  programs.home-manager.enable = true;
}
