{ pkgs, ... }:
let
  # Builds the Atlassian Rovo MCP auth header, Basic base64(email:api_token),
  # from Doppler on every connect, so the token never lands in the Nix store.
  # Claude Code strips TOKEN/KEY/AUTH-named env vars from plugin servers, so
  # the secrets are read through the logged-in doppler CLI instead.
  atlassianHeaders = pkgs.writeShellScript "atlassian-mcp-headers" ''
    set -euo pipefail
    get() { ${pkgs.doppler}/bin/doppler secrets get "$1" --plain --project shared --config lf; }
    user=$(get ATLASSIAN_API_USERNAME)
    token=$(get ATLASSIAN_API_TOKEN)
    auth=$(printf '%s:%s' "$user" "$token" | ${pkgs.coreutils}/bin/base64 -w0)
    printf '{"Authorization":"Basic %s"}' "$auth"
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
  };

  # headersHelper is Claude Code-only, so this stays out of ~/.config/mcp/mcp.json.
  programs.claude-code.mcpServers.atlassian = {
    url = "https://mcp.atlassian.com/v2/mcp";
    headersHelper = "${atlassianHeaders}";
  };
}
