{ inputs, pkgs, ... }:
let
  tny = inputs.tny.packages.${pkgs.stdenv.hostPlatform.system}.default;
in
{
  home.packages = [
    # Our nixpkgs' cargo setup hook forces system libraries (AWS_LC_SYS_USE_SYSTEM=1),
    # which tny's own nixpkgs pin does not. tny builds its pinned aws-lc from source
    # (it brings cmake for that), so opt out of the hook.
    (tny.overrideAttrs { dontCargoUseSystemLibs = true; })
  ];
}
