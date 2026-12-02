{ config, lib, ... }:
{
  options.workstation.pi.enableLocalMcp = lib.mkEnableOption "the wit and cns MCP servers (requires both commands on PATH)";
  config.home.file."${config.programs.pi-coding-agent.configDir}/mcp.json".text = builtins.toJSON {
    mcpServers = {
      radius = {
        type = "http";
        url = "https://radius.pi.dev/mcp";
        auth = {
          provider = "radius";
        };
      };
    }
    // lib.optionalAttrs config.workstation.pi.enableLocalMcp {
      wit = {
        type = "stdio";
        command = "wit";
        args = [ "mcp" ];
        description = "Run POSIX-like commands to explore remote github repos.";
      };
      cns = {
        type = "stdio";
        command = "cns";
        args = [ "mcp" ];
        description = "Run commands across the network of connected devices via CNS";
      };
    };
  };
}
