{ config, pkgs, ... }:

{
  imports = [
    ./modules/atuin.nix
    ./modules/bash.nix
    ./modules/claude.nix
    ./modules/core.nix
    ./modules/dev-tools.nix
    ./modules/fnox.nix
    ./modules/git.nix
    ./modules/nh.nix
    ./modules/nixvim.nix
    ./modules/pi.nix
    ./modules/tmux.nix
  ];

  home.username = "tomas";
  home.homeDirectory = "/Users/tomas";
  home.stateVersion = "26.11"; # Please read the comment before changing.
  home.sessionVariables = {
    EDITOR = "nvim";
  };

  # No programs.home-manager: nh (modules/nh.nix) does the switching, so the CLI is dead weight.
}
