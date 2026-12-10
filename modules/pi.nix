{ inputs, pkgs, ... }:
let
  pi = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.pi;
in
{
  programs.pi-coding-agent = {
    enable = true;
    package = pi;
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
      # pi installs these with npm, and Node is not in the profile. When adding or updating
      # them, run pi as `nix shell nixpkgs#nodejs_24 -c pi …`: a bare `npm` here would be
      # Windows' (WSL interop puts /mnt/c/Program Files/nodejs on PATH).
      packages = [
        "npm:pi-atuin"
        "npm:@nothumanwork/pi-tps"
        "npm:@nothumanwork/pi-worktree"
        "npm:@nothumanwork/pi-context-management"
        "npm:@sanity-labs/pi-mcp-events"
      ];
    };
  };
}
