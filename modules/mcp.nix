{ pkgs, ... }:
{
  programs.mcp.enable = true;
  programs.mcp.servers = {
    doppler = {
      command = "npx";
      args = [
        "-y"
        "@dopplerhq/mcp-server"
      ];
    };
  };
}
