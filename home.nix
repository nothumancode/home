{ config, pkgs, ... }:

{
  imports = [
    ./modules/atuin.nix
    ./modules/bash.nix
    ./modules/claude.nix
    ./modules/core.nix
    ./modules/git.nix
    ./modules/mcp.nix
    ./modules/nh.nix
    ./modules/pi.nix
    ./modules/tls.nix
    ./modules/vim.nix
  ];

  home.username = "rodat";
  home.homeDirectory = "/home/rodat";
  home.stateVersion = "26.11"; # Please read the comment before changing.

  # No programs.home-manager: nh (modules/nh.nix) does the switching, so the CLI is dead weight.

  # The default pulls all of Nix's systemd just for systemctl; the host has its own.
  systemd.user.systemctlPath = "/usr/bin/systemctl";

  # The default archive holds every locale (~220 MiB); this one holds only C.UTF-8 and en_US.UTF-8.
  i18n.glibcLocales = pkgs.glibcLocalesUtf8;
}
