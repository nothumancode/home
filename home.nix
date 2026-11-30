{
  inputs,
  lib,
  pkgs,
  unfreePackages,
  ...
}:

{
  # switches off 'man home-configuration.nix'
  manual.manpages.enable = false;

  imports = [
    inputs.wit.homeManagerModules.default
    inputs.capnshell.homeModules.default
    inputs.brain.homeManagerModules.default
    inputs.nix-index-database.homeModules.nix-index
    ./modules/agents.nix
    ./modules/git.nix
    ./modules/neovim.nix
    ./modules/packages.nix
    ./modules/shell.nix
  ];

  home = {
    username = "rodat";
    homeDirectory = "/home/rodat";
    stateVersion = "26.05";

    sessionPath = [ "$HOME/.local/bin" ];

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
    # Used where the Nix daemon trusts these caches (AGENTS.md); elsewhere Nix warns and builds.
    configFile."nix/nix.conf".text = ''
      extra-substituters = https://thehuman.cachix.org https://nixpkgs-python.cachix.org
    '';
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

  programs = {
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
}
