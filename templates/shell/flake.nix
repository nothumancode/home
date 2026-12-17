{
  inputs.nixpkgs.url = "https://flakehub.com/f/NixOS/nixpkgs/0.1";

  outputs =
    { self, nixpkgs, ... }:
    let
      each =
        f:
        nixpkgs.lib.genAttrs [ "aarch64-darwin" "aarch64-linux" "x86_64-linux" ] (
          system: f nixpkgs.legacyPackages.${system}
        );
    in
    {
      devShells = each (p: {
        default = p.mkShell {
          packages = with p; [
            direnv
            hk
            lean4
            tlaplus18
            nixfmt
            bashInteractive
            shellcheck
            shfmt
            (import ./hegel.nix p)
          ];
        };
      });
      formatter = each (
        p:
        p.writeShellScriptBin "fmt" ''
          set -e
          ${p.nixfmt}/bin/nixfmt flake.nix hegel.nix
          ${p.shfmt}/bin/shfmt -w src
        ''
      );
      packages = each (p: {
        default = p.writeShellApplication {
          name = "app";
          text = builtins.readFile ./src/main.sh;
        };
      });
      checks = each (
        p:
        let
          app = self.packages.${p.stdenv.hostPlatform.system}.default;
        in
        {
          test =
            p.runCommand "check"
              {
                nativeBuildInputs = [
                  p.shfmt
                  p.shellcheck
                  (import ./hegel.nix p)
                  app
                ];
              }
              ''
                cd ${./.}
                shfmt -d src
                shellcheck src/*.sh
                if [[ -d tests ]]; then pytest -p no:cacheprovider tests; fi
                touch "$out"
              '';
        }
      );
    };
}
