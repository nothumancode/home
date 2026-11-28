{
  cachixConfig,
  lib,
  pkgs,
  tier,
  ...
}:

let
  lazy = tier == "lazy";

  # A command that stands in for a package and downloads it from the binary cache the
  # first time it runs. The stand-in names the package's store path without depending on
  # it, so the generation does not contain the package. Only a download: this works under
  # gVisor too. CI builds the same package for the `agent` profiles of the same commit,
  # which is what puts it in the cache.
  onFirstUse =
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
        roots="''${XDG_STATE_HOME:-$HOME/.local/state}/home-manager/on-first-use"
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
  # `onFirstUse.package pkgs.foo` is pkgs.foo, or in the `lazy` tier its stand-in;
  # `onFirstUse.exe` is the path of its main program.
  _module.args.onFirstUse = {
    package = package: if lazy then onFirstUse package else package;
    exe = package: lib.getExe (if lazy then onFirstUse package else package);
  };
}
