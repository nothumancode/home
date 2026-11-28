{
  cachixConfig,
  config,
  lib,
  pkgs,
  ...
}:

let
  # A command that stands in for a package and downloads it from the binary cache the
  # first time it runs. It names the package's store path without depending on it, so
  # the generation does not contain the package. CI builds `checks.first-use`, which is
  # what puts the package in the cache.
  standIn =
    package:
    let
      exe = builtins.unsafeDiscardStringContext (lib.getExe package);
      # The output that holds the program: /nix/store/<hash>-<name>.
      storePath = lib.concatStringsSep "/" (lib.take 4 (lib.splitString "/" exe));
    in
    pkgs.writeShellScriptBin (baseNameOf exe) ''
      if [[ ! -e ${exe} ]]; then
        echo "${baseNameOf exe}: downloading ${package.name} (first use)" >&2
        PATH="$PATH:$HOME/.nix-profile/bin:/nix/var/nix/profiles/default/bin"
        roots="''${XDG_STATE_HOME:-$HOME/.local/state}/home-manager/first-use"
        mkdir -p "$roots"
        nix-store --realise ${storePath} --add-root "$roots/${baseNameOf exe}" \
          --option extra-substituters ${lib.escapeShellArg (lib.head cachixConfig.substituters)} \
          --option extra-trusted-public-keys ${lib.escapeShellArg (lib.head cachixConfig.publicKeys)} \
          >/dev/null
      fi
      exec ${exe} "$@"
    '';
in
{
  options.firstUse = {
    packages = lib.mkOption {
      type = lib.types.attrsOf lib.types.package;
      default = { };
      description = ''
        Project tools that are not needed on every machine: each is downloaded the first
        time its command runs instead of with the profile.
      '';
    };
    commands = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      readOnly = true;
      description = "For each of `packages`, the command to run in its place.";
    };
  };

  config.firstUse.commands = lib.mapAttrs (
    _: package: lib.getExe (standIn package)
  ) config.firstUse.packages;
}
