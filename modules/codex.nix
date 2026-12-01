# The coding agents: Claude Code, Codex, Pi, and brain's session hooks for all three.
# The agents come from llm-agents (numtide), which tracks each upstream release daily.
{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:

let
  llmAgents = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system};

  codexWrapped = pkgs.writeShellApplication {
    name = "codex";
    passthru = { inherit (llmAgents.codex) version; };
    runtimeInputs = [ pkgs.doppler ];
    text = ''
      ${lib.getExe pkgs.doppler} run \
        --project default \
        --config dev_codex \
        -- \
        ${lib.getExe llmAgents.codex} "$@"
    '';
  };

  defaultProvider = "chatgpt";
  defaultModel = "gpt-6.2-astra";
  defaultThinkingLevel = "xhigh";
in
{
  programs = {
    codex = {
      enable = true;
      # Codex writes trust and its own settings to config.toml; keep it writable.
      package = codexWrapped;
      mutableSettings = true;
      settings = {
        model = "gpt-6.2-astra";
        model_reasoning_effort = "xhigh";
        model_provider = "chatgpt";
        service_tier = "default";
        model_providers.chatgpt = {
          env_key = "CHATGPT_GATEWAY_TOKEN";
          model_catalog_url = "https://codex.tomasroda.com/v1/models";
          base_url = "https://codex.tomasroda.com/v1";
          requires_openai_auth = false;
          supports_websockets = true;
          wire_api = "responses";
        };
        shell_environment_policy = {
          exclude = [ "CODEX_GATEWAY_TOKEN" ];
        };
        # The login lives in ~/.codex/auth.json (`codex login`), not a system keyring.
        cli_auth_credentials_store = "file";
      };
    };
  };
}
