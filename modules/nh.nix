# nh drives this Home Manager config: `rebuild` applies it, the nh-clean timer prunes old generations.
{ config, lib, pkgs, ... }:
let
  cfg = config.programs.nh;

  rebuild = pkgs.writeShellApplication {
    name = "rebuild";
    # Pass the flake explicitly: NH_FLAKE is only present in shells started after a switch.
    # --no-rom for the same reason as NH_ROM below.
    text = ''
      exec ${lib.getExe cfg.package} home switch --no-rom --backup-extension backup ${lib.escapeShellArg cfg.flake} "$@"
    '';
  };
in
{
  programs.nh = {
    enable = true;
    # Exported as NH_FLAKE so bare `nh home switch|build|repl` find this config;
    # nh picks homeConfigurations.<user>@<host>, then .<user> (here: rodat).
    flake = "${config.home.homeDirectory}/.config/home-manager";

    clean = {
      enable = true;
      dates = "weekly";
      extraArgs = [
        # nh's own defaults (--keep 1 --keep-since 0h) leave no rollback target.
        "--keep"
        "5"
        "--keep-since"
        "14d"
        # Determinate Nixd already garbage-collects the store; this timer only drops
        # old generations and gcroots so Nixd can reclaim them.
        "--no-gc"
      ];
    };
  };

  # User units start with PATH=/usr/local/bin:/usr/bin, which lacks the Determinate `nix`
  # that `nh clean` calls; the Home Manager module only sets PATH for launchd.
  systemd.user.services.nh-clean.Service.Environment = [
    "PATH=/nix/var/nix/profiles/default/bin:/usr/local/bin:/usr/bin"
  ];

  # nh's build monitor (rom) prints "ignored unsupported internal-JSON start type 10113"
  # and "result type 10114" on every build: those are Determinate Nix's own log events,
  # which rom does not know and upstream will not add (manic-systems/rom#115, #127).
  # Without rom, Nix draws its own progress bar; nh's diff is unchanged.
  home.sessionVariables.NH_ROM = "0";

  home.packages = [ rebuild ];
}
