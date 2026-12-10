{
  config,
  lib,
  pkgs,
  ...
}:
let
  # Atlassian Rovo MCP as a plain stdio server, so every MCP client can run it.
  # mcp-proxy bridges stdio to the remote streamable-HTTP endpoint and sends
  # HTTP Basic auth (email:api_token). The launcher fetches both secrets from
  # Doppler in one call and hands them to mcp-proxy in-process, so they never
  # appear in the Nix store, a process command line or the environment.
  mcpProxyEntry = "${pkgs.mcp-proxy}/bin/.mcp-proxy-wrapped";

  atlassianLauncher = pkgs.writeScript "atlassian-mcp.py" ''
    #!${pkgs.python3.interpreter} -I
    import json, os, runpy, subprocess, sys

    # The system bundle holds the Zscaler root that intercepts TLS here; set it
    # explicitly because harnesses may not pass NIX_SSL_CERT_FILE through.
    ca_bundle = (os.environ.get("SSL_CERT_FILE") or os.environ.get("NIX_SSL_CERT_FILE")
                 or "/etc/ssl/certs/ca-certificates.crt")

    secrets = json.loads(subprocess.run(
        ["${pkgs.doppler}/bin/doppler", "secrets", "get",
         "ATLASSIAN_API_USERNAME", "ATLASSIAN_API_TOKEN", "--json",
         "--project", "shared", "--config", "lf"],
        stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, check=True, text=True,
    ).stdout)

    sys.argv = [
        "mcp-proxy", "--transport", "streamablehttp", "--log-level", "WARNING",
        "--verify-ssl", ca_bundle,
        "--username", secrets["ATLASSIAN_API_USERNAME"]["computed"],
        "--password", secrets["ATLASSIAN_API_TOKEN"]["computed"],
        "https://mcp.atlassian.com/v2/mcp",
    ]
    runpy.run_path("${mcpProxyEntry}", run_name="__main__")
  '';

  # The launcher relies on how nixpkgs wraps mcp-proxy; fail the build, not
  # the MCP connection, if a nixpkgs bump changes that.
  atlassianMcp = pkgs.runCommand "atlassian-mcp" { } ''
    head -n1 ${mcpProxyEntry} | grep -qF '#!${pkgs.python3}/' || {
      echo "mcp-proxy no longer ships ${mcpProxyEntry} on pkgs.python3; update modules/mcp.nix" >&2
      exit 1
    }
    ln -s ${atlassianLauncher} $out
  '';
in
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
    atlassian.command = "${atlassianMcp}";
  };

  # pi reads its MCP servers from ~/.pi/agent/mcp.json. Render the same list
  # as ~/.config/mcp/mcp.json (programs.mcp does it this way) so every
  # harness gets the same servers.
  home.file.".pi/agent/mcp.json".text = builtins.toJSON {
    mcpServers = lib.mapAttrs (
      _: server:
      lib.hm.mcp.transformMcpServer {
        inherit server;
        extraTransforms = [ lib.hm.mcp.addType ];
        exclude = [ "serverUrl" ];
      }
    ) config.programs.mcp.servers;
  };
}
