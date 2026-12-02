{ self, inputs, ... }:
let
  nixCaches = import ../nix/caches.nix;
in
{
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
              pkgs.shellcheck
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
            shellcheck bootstrap.sh tests/bootstrap.sh
            # bootstrap.sh trusts the caches before Nix can evaluate anything, so it
            # carries its own copy of modules/nix/caches.nix.
            for line in ${
              pkgs.lib.escapeShellArgs [
                ''substituters="${pkgs.lib.concatStringsSep " " nixCaches.defaultUrls}"''
                ''trusted_substituters="${pkgs.lib.concatStringsSep " " nixCaches.trustedUrls}"''
                ''trusted_public_keys="${pkgs.lib.concatStringsSep " " nixCaches.publicKeys}"''
              ]
            }; do
              if ! grep -qxF -- "$line" bootstrap.sh; then
                echo "bootstrap.sh differs from modules/nix/caches.nix; it should have the line: $line" >&2
                exit 1
              fi
            done
            touch "$out"
          '';
    };
  };
}
