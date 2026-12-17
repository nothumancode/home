{
  inputs = {
    nixpkgs.url = "https://flakehub.com/f/NixOS/nixpkgs/0.1";
    pyproject-nix.url = "github:pyproject-nix/pyproject.nix";
    pyproject-nix.inputs.nixpkgs.follows = "nixpkgs";
    uv2nix = {
      url = "github:pyproject-nix/uv2nix";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.pyproject-nix.follows = "pyproject-nix";
    };
    pyproject-build-systems.url = "github:pyproject-nix/build-system-pkgs";
    pyproject-build-systems.inputs = {
      nixpkgs.follows = "nixpkgs";
      pyproject-nix.follows = "pyproject-nix";
      uv2nix.follows = "uv2nix";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      pyproject-nix,
      uv2nix,
      pyproject-build-systems,
      ...
    }:
    let
      each =
        f:
        nixpkgs.lib.genAttrs [ "aarch64-darwin" "aarch64-linux" "x86_64-linux" ] (
          system: f nixpkgs.legacyPackages.${system}
        );
      workspace = uv2nix.lib.workspace.loadWorkspace { workspaceRoot = ./.; };
      venv =
        p: deps:
        let
          python = p.python313;
          packages = (p.callPackage pyproject-nix.build.packages { inherit python; }).overrideScope (
            p.lib.composeManyExtensions [
              pyproject-build-systems.overlays.wheel
              (workspace.mkPyprojectOverlay { sourcePreference = "wheel"; })
            ]
          );
        in
        (packages.mkVirtualEnv "app" deps).overrideAttrs {
          meta.mainProgram = "app";
          # Keep macOS launcher signatures independent of temporary build paths.
          postFixup = p.lib.optionalString p.stdenv.hostPlatform.isDarwin ''
            ln -sfn ${python.interpreter} "$out/bin/${python.executable}"
          '';
        };
      devEnv = p: venv p workspace.deps.all;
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
            uv
            ruff
            (devEnv p)
          ];
          UV_NO_SYNC = "1";
          UV_PROJECT_ENVIRONMENT = devEnv p;
          shellHook = ''export PYTHONPATH="$PWD/src"'';
        };
      });
      formatter = each (
        p:
        p.writeShellScriptBin "fmt" ''
          set -e
          ${p.nixfmt}/bin/nixfmt flake.nix
          ${p.ruff}/bin/ruff format .
        ''
      );
      packages = each (p: {
        default = venv p workspace.deps.default;
      });
      checks = each (p: {
        inherit (self.packages.${p.stdenv.hostPlatform.system}) default;
        test =
          p.runCommand "check"
            {
              nativeBuildInputs = [
                p.ruff
                (devEnv p)
              ];
            }
            ''
              cd ${./.}
              ruff format --no-cache --check .
              ruff check --no-cache .
              # Pytest exits with 5 when no tests have been added yet.
              python -m pytest -p no:cacheprovider || test "$?" = 5
              touch "$out"
            '';
      });
    };
}
