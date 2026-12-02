{ pkgs, ... }: { home.packages = [ (import ./package.nix pkgs) ]; }
