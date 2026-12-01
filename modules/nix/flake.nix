{
  description = "Nix cache policy — standalone and Home Manager";

  inputs = {
    nixpkgs.url = "https://channels.nixos.org/nixpkgs-unstable/nixexprs.tar.xz";
    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };
  };

  outputs =
    inputs@{ flake-parts, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      flake.homeModules.default = ./nix.nix;
      perSystem = { config, pkgs, ... }: {
        packages.default = (import ./caches.nix).mkTrustCaches pkgs;
        checks.standalone = pkgs.runCommand "test-trust-caches" { } ''
          echo 'max-jobs = 2' > fixture.conf
          cp fixture.conf original.conf
          ${pkgs.lib.getExe config.packages.default} --dry-run --file "$PWD/fixture.conf" > plan
          grep -F '+extra-trusted-public-keys = ' plan
          cmp original.conf fixture.conf
          touch "$out"
        '';
      };
    };
}
