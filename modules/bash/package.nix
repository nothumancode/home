pkgs:
let
  inherit (pkgs) lib;
  cfg = import ./settings.nix;
  rcfile = pkgs.writeText "workstation-bashrc" ''
    ${builtins.readFile ./session-path.sh}
    HISTSIZE=${toString cfg.historySize}
    HISTFILESIZE=${toString cfg.historyFileSize}
    HISTCONTROL=${lib.escapeShellArg (lib.concatStringsSep ":" cfg.historyControl)}
    HISTIGNORE=${lib.escapeShellArg (lib.concatStringsSep ":" cfg.historyIgnore)}
    shopt -s ${lib.escapeShellArgs cfg.shellOptions}
    ${lib.concatStringsSep "\n" (
      lib.mapAttrsToList (k: v: "alias ${k}=${lib.escapeShellArg v}") cfg.shellAliases
    )}
    source ${pkgs.bash-completion}/share/bash-completion/bash_completion
    ${import ./interactive.nix { inherit lib pkgs; }}
  '';
in
pkgs.writeShellScriptBin "workstation-bash" ''
  # Keep the caller's tools first; provide the git aliases and WSL filter dependencies.
  export PATH="''${PATH:+$PATH:}${
    lib.makeBinPath [
      pkgs.gitMinimal
      pkgs.coreutils
      pkgs.gnugrep
    ]
  }"
  exec ${lib.getExe pkgs.bashInteractive} --noprofile --rcfile ${rcfile} "$@"
''
