{
  config,
  lib,
  pkgs,
  ...
}:
{
  # Exclude Windows executables from WSL command lookup; full paths still work.
  home.sessionVariablesExtra = builtins.readFile ./session-path.sh;
  programs.bash = import ./settings.nix // {
    enable = true;
    enableCompletion = true;
    # Load ble.sh after direnv, fzf and zoxide's prompt hooks, when enabled.
    initExtra = lib.mkOrder 2500 (
      import ./interactive.nix {
        inherit lib pkgs;
        fzfPackage = if config.programs.fzf.enable then config.programs.fzf.package else null;
        enableZoxide = config.programs.zoxide.enable;
      }
    );
  };
}
