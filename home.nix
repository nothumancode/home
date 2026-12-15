{
  config,
  pkgs,
  ...
}:

{
  imports = [
    ./modules/atuin.nix
    ./modules/claude.nix
    ./modules/codex.nix
    ./modules/caffeinate.nix
    ./modules/core.nix
    ./modules/direnv.nix
    ./modules/dev-tools.nix
    ./modules/fnox.nix
    ./modules/git.nix
    ./modules/nh.nix
    ./modules/nixvim.nix
    ./modules/pi.nix
    ./modules/shell.nix
    ./modules/tmux.nix
  ];

  home.username = "tomas";
  home.homeDirectory =
    (if pkgs.stdenv.hostPlatform.isDarwin then "/Users/" else "/home/") + config.home.username;
  home.stateVersion = "26.11"; # Please read the comment before changing.
  # Keep earlier backups, even when an unmanaged dotfile reappears.
  home.backupCommand = toString (
    pkgs.writeShellScript "home-manager-backup" ''
      base="$1.''${HOME_MANAGER_BACKUP_EXT:-backup}"
      dest="$base"
      n=0
      while [[ -e "$dest" || -L "$dest" ]]; do
        n=$((n + 1))
        dest="$base.$n"
      done
      exec ${pkgs.coreutils}/bin/mv -T --update=none-fail -- "$1" "$dest"
    ''
  );

  home.sessionVariables = {
    EDITOR = "nvim";
    CLOUDSDK_BILLING_QUOTA_PROJECT = "default-rodat";
    CLOUDSDK_CORE_PROJECT = "default-rodat";
  };

  nix.package = pkgs.nix; # Required by Home Manager to validate nix.conf.
  nix.settings = {
    extra-substituters = [ "https://cache.numtide.com" ];
    extra-trusted-public-keys = [
      "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="
    ];
  };

  # No programs.home-manager: nh (modules/nh.nix) does the switching, so the CLI is dead weight.
}
