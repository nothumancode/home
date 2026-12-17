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
            zig_0_16
            ziglint
            time
            (import ./hegel.nix p)
          ];
        };
      });
      formatter = each (
        p:
        p.writeShellScriptBin "fmt" ''
          set -e
          ${p.nixfmt}/bin/nixfmt flake.nix hegel.nix
          ${p.zig_0_16}/bin/zig fmt build.zig src
        ''
      );
      packages = each (p: {
        default = p.stdenvNoCC.mkDerivation {
          name = "app";
          src = ./.;
          nativeBuildInputs = [ p.zig_0_16 ];
          nativeCheckInputs = [
            p.ziglint
            (import ./hegel.nix p)
          ];
          buildPhase = ''
            export ZIG_GLOBAL_CACHE_DIR="$TMPDIR/zig-cache"
            zig build -Doptimize=ReleaseSafe --prefix "$out"
          '';
          doCheck = true;
          checkPhase = ''
            zig fmt --check build.zig src
            ziglint build.zig src
            zig build test
            if [[ -d tests ]]; then PATH="$out/bin:$PATH" pytest tests; fi
          '';
          dontInstall = true;
          meta.mainProgram = "app";
        };
      });
      checks = self.packages;
    };
}
