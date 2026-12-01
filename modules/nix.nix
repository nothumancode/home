{ lib, pkgs, ... }:

let
  nixCaches = import ./nix/caches.nix;
  trustCaches = nixCaches.mkTrustCaches pkgs;
in
{
  home.packages = [
    trustCaches
  ];

  # Query the default binary caches when the Nix daemon trusts them (run `trust-caches`
  # once per machine); elsewhere Nix warns and builds locally.
  xdg.configFile."nix/nix.conf".text = ''
    extra-substituters = ${lib.concatStringsSep " " nixCaches.defaultUrls}
  '';

  # Read-only reminder if the machine's Nix daemon does not yet trust every configured
  # cache/key. Never touches /etc or invokes sudo during activation.
  home.activation.checkNixCaches = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    if ! ${lib.getExe trustCaches} --check --quiet; then
      echo "note: Nix daemon does not yet trust all configured caches; run 'trust-caches'" >&2
    fi
  '';
}
