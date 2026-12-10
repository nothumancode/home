{ inputs, pkgs, ... }:
let
  pi = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.pi;
in
{
  programs.pi-coding-agent = {
    enable = true;
    package = pi;
    settings = {
      defaultModel = "gpt-6.2-astra";
      defaultProvider = "openai";
      defaultThinkingLevel = "xhigh";
      defaultProjectTrust = "always";
      scopedModels = [
        "openai/gpt-6.2-astra"
        "openrouter/~anthropic/claude-fable-latest"
        "openrouter/~anthropic/claude-opus-latest"
        "openrouter/~anthropic/claude-sonnet-latest"
        "radius/gemini-4-neon"
      ];
      compaction.enabled = true;
      defaultTools = [ "+codemode" ];
      packages = [
        "npm:pi-atuin"
        "npm:@nothumanwork/pi-tps"
        "npm:@nothumanwork/pi-worktree"
        "npm:@nothumanwork/pi-context-management"
        "npm:@sanity-labs/pi-mcp-events"
      ];
      models = {
        providers = {
          openai.modelOverrides = {
            "gpt-6.2-astra".contextWindow = 400000;
          };
          openrouter.modelOverrides = {
            "~anthropic/claude-fable-latest".contextWindow = 400000;
            "~anthropic/claude-opus-latest".contextWindow = 400000;
            "~anthropic/claude-sonnet-latest".contextWindow = 400000;
          };
          radius.modelOverrides = {
            "gemini-4-neon".contextWindow = 400000;
          };
        };
      };
    };
  };
}
