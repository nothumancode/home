{
  flake.modules.homeManager.nix = ./nix.nix;
  perSystem = { config, pkgs, ... }: {
    packages.trust-caches = (import ./caches.nix).mkTrustCaches pkgs;
    checks.trust-caches-standalone = pkgs.runCommand "test-trust-caches" { } ''
      echo 'max-jobs = 2' > fixture.conf
      cp fixture.conf original.conf
      ${pkgs.lib.getExe config.packages.trust-caches} --dry-run --file "$PWD/fixture.conf" > plan
      grep -F '+extra-trusted-public-keys = ' plan
      cmp original.conf fixture.conf
      touch "$out"
    '';
  };
}
