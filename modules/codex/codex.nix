{
  programs.codex = {
    enable = true;
    # Codex writes trust and its own settings to config.toml; keep it writable.
    mutableSettings = true;
    settings = {
      model = "gpt-6.2-astra";
      model_reasoning_effort = "xhigh";
      model_provider = "chatgpt";
      service_tier = "default";
      model_providers.chatgpt = {
        # Codex refuses to load a provider without a name.
        name = "chatgpt";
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
}
