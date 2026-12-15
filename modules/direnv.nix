{ pkgs, ... }:
{
  programs.direnv = {
    enable = true;
    enableBashIntegration = pkgs.stdenv.hostPlatform.isLinux;
    enableZshIntegration = pkgs.stdenv.hostPlatform.isDarwin;
    nix-direnv.enable = true;
    nix-direnv.enableFlakes = true;
  };
}
