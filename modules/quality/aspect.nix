{ self, inputs, ... }: {
  perSystem = { config, pkgs, ... }: {
    formatter = pkgs.nixfmt-tree.override {
      runtimeInputs = with pkgs; [
        deadnix
        stylua
      ];
      settings = {
        on-unmatched = "debug";
        formatter = {
          deadnix = {
            command = "deadnix";
            options = [ "--edit" ];
            includes = [ "*.nix" ];
          };
          stylua = {
            command = "stylua";
            options = [ "--no-editorconfig" ];
            includes = [ "*.lua" ];
          };
        };
      };
    };

    checks = config.packages // {
      modular-profiles = import ../../tests/modular-profiles.nix {
        inherit (inputs) home-manager;
        inherit (self) homeModules;
        inherit pkgs;
        inherit (config) packages;
      };
      style =
        pkgs.runCommand "style"
          {
            nativeBuildInputs = [
              config.formatter
              pkgs.actionlint
              pkgs.statix
            ];
          }
          ''
            cp -r ${self} tree
            chmod -R u+w tree
            cd tree
            HOME="$TMPDIR" treefmt --ci --tree-root .
            statix check .
            actionlint .github/workflows/*.yml
            touch "$out"
          '';
    };
  };
}
