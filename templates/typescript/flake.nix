{
  inputs = {
    nixpkgs.url = "https://flakehub.com/f/NixOS/nixpkgs/0.1";
    bun2nix.url = "github:Mic92/bun2nix/3dd3c3385f34f20f597bb284916f5691c17e6cc5";
    bun2nix.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs =
    {
      self,
      nixpkgs,
      bun2nix,
      ...
    }:
    let
      each =
        f:
        nixpkgs.lib.genAttrs [ "aarch64-darwin" "aarch64-linux" "x86_64-linux" ] (
          system: f nixpkgs.legacyPackages.${system}
        );
      converter = p: bun2nix.packages.${p.stdenv.hostPlatform.system}.default;
      install =
        p:
        let
          cache = (converter p).fetchBunDeps {
            bunNix = ./bun.nix;
            patchShebangs = false;
          };
        in
        ''
          bun install --silent --offline --frozen-lockfile --ignore-scripts --linker=hoisted \
            --backend=copyfile --cache-dir=${cache}/share/bun-cache
        '';
      env =
        p:
        p.lib.optionalAttrs p.stdenv.hostPlatform.isLinux {
          LD_LIBRARY_PATH = p.lib.makeLibraryPath [ p.stdenv.cc.cc.lib ];
        };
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
            bun
            nodejs_24
            oxlint
            oxfmt
            (converter p)
          ];
          env = env p;
          shellHook = ''
            ${install p}
            export PATH="$PWD/node_modules/.bin:$PATH"
          '';
        };
      });
      formatter = each (
        p:
        p.writeShellScriptBin "fmt" ''
          set -e
          ${p.nixfmt}/bin/nixfmt flake.nix
          ${p.oxfmt}/bin/oxfmt --write .
        ''
      );
      packages = each (p: {
        default = p.stdenvNoCC.mkDerivation {
          name = "app";
          src = ./.;
          env = env p;
          nativeBuildInputs = with p; [
            bun
            nodejs_24
            makeWrapper
            oxfmt
            oxlint
          ];
          buildPhase = ''
            export HOME="$TMPDIR"
            ${install p}
            oxfmt --check .
            oxlint --deny-warnings .
            node node_modules/.bin/tsc --noEmit
            bun test --pass-with-no-tests
            bun build src/main.ts --target=bun --outfile=main.js
          '';
          installPhase = ''
            mkdir -p "$out/bin"
            cp main.js "$out/"
            makeWrapper ${p.bun}/bin/bun "$out/bin/app" --add-flags "--no-install $out/main.js"
          '';
          meta.mainProgram = "app";
        };
      });
      checks = self.packages;
    };
}
