inputs: { pkgs, ... }: { home.packages = import ./list.nix { inherit inputs pkgs; }; }
