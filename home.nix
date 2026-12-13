{ config, pkgs, ... }:

{
  imports = [
    ./modules/atuin.nix
    ./modules/claude.nix
    ./modules/codex.nix
    ./modules/caffeinate.nix
    ./modules/core.nix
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
  home.sessionVariables = {
    EDITOR = "nvim";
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
