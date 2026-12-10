{ config, pkgs, ... }:

{
  imports = [
    ./modules/atuin.nix
    ./modules/bash.nix
    ./modules/claude.nix
    ./modules/core.nix
    ./modules/git.nix
    ./modules/home-manager.nix
    ./modules/mcp.nix
    ./modules/nixvim.nix
    ./modules/pi.nix
    ./modules/tls.nix
    ./modules/utilities.nix
  ];

  home.username = "rodat";
  home.homeDirectory = "/home/rodat";
  home.stateVersion = "26.11"; # Please read the comment before changing.
  home.sessionVariables = {
    EDITOR = "nvim";
  };

  programs.home-manager.enable = true;
}
