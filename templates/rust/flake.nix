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
            cargo
            rustc
            clippy
            rustfmt
          ];
        };
      });
      formatter = each (
        p:
        p.writeShellScriptBin "fmt" ''
          set -e
          ${p.nixfmt}/bin/nixfmt flake.nix
          PATH=${p.rustfmt}/bin:$PATH ${p.cargo}/bin/cargo fmt --all
        ''
      );
      packages = each (p: {
        default = p.rustPlatform.buildRustPackage {
          pname = "app";
          version = "0.1.0";
          src = ./.;
          cargoLock.lockFile = ./Cargo.lock;
          nativeCheckInputs = [
            p.clippy
            p.rustfmt
          ];
          checkType = "debug";
          preCheck = ''
            cargo fmt --all --check
            cargo clippy --frozen --all-targets -- -D warnings
          '';
        };
      });
      checks = self.packages;
    };
}
