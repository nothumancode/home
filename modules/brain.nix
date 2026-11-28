{ pkgs, ... }:

{
  # github:thehumanworks/brain supports Linux only.
  programs.brain = {
    enable = pkgs.stdenv.hostPlatform.isLinux;
    installHooks = true;
  };
}
