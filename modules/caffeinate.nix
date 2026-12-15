{ lib, pkgs, ... }:
{
  launchd.agents.caffeinate = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin {
    enable = true;
    config = {
      ProgramArguments = [
        "/usr/bin/caffeinate"
        # Block idle sleep and, on AC power, system sleep. Let the display sleep.
        "-is"
      ];
      KeepAlive = true;
    };
  };

  systemd.user.services.caffeinate = lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
    Unit.description = "Prevent idle system sleep";

    Service = {
      ExecStart = "${pkgs.systemd}/bin/systemd-inhibit --what=idle --mode=block --why=\"Prevent idle sleep\" ${pkgs.coreutils}/bin/sleep infinity";
      Restart = "always";
    };

    Install.WantedBy = [ "default.target" ];
  };
}
