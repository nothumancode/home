{ lib, pkgs, ... }:
let
  # Keep nixpkgs' native installer wrapper and Linux fixups, but pin the binaries
  # from https://downloads.claude.ai/claude-code-releases/<version>/manifest.zst.json.
  claude-code = pkgs.claude-code.override {
    manifest = {
      version = "2.1.346";
      platforms = lib.mapAttrs (_: checksum: {
        binary = "claude.zst";
        inherit checksum;
      }) {
        darwin-arm64 = "c9458c623c8ed12e01f97fd75e7bacb5e401a624b7da2ede0c346e44d30541a3";
        linux-x64 = "1f7663578db0a763a9cc295f4176fdcf9c680c019345f4925a77e35f43a3553e";
        linux-arm64 = "051e9b4128d7d97658950b0a9d0f86d9dafdfa202c2c2cd9442cae1dbbfa9b1a";
      };
    };
  };

  modelSettings = {
    model = "claude-opus-5-5";
    attribution = {
      commit = "";
      pr = "";
      sessionUrl = false;
    };
    modelSettings = {
      "claude-opus-5-5" = {
        effortLevel = "xhigh";
      };
      "claude-fable-5-2" = {
        effortLevel = "high";
      };
    };
    switchModelsOnFlag = false;
    effortLevel = "xhigh";
    advisorModel = "fable";
    alwaysThinkingEnabled = true;
    outputStyle = "Default";
    showThinkingSummaries = true;
    teammateDefaultModel = "claude-opus-5-5";
  };

  harnessSettings = {
    channelsEnabled = true;
    claudeInChromeDefaultEnabled = false;
    dialogExpiry = "60s";
    enableArtifact = true;
    enableWorkflows = true;
    feedbackDrafts = "off";
    feedbackSurveyRate = 0;
    inputNeededNotifEnabled = false;
    respectGitignore = true;
    respondToBashCommands = false;
    skipAutoPermissionPrompt = true;
    skipDangerousModePermissionPrompt = true;
    syncClaudeAiPlugins = true;
    syncClaudeAiSkills = true;
  };

  cacheSettings = {
    promptCacheTtl = "1h";
    subagentPromptcacheTtl = "1h";
  };

  contextManagementSettings = {
    autoCompactEnabled = true;
    autoCompactWindow = 400000;
    autoMemoryEnabled = true;
    idleCompaction = true;
  };

  tuiSettings = {
    autoScrollEnabled = true;
    bashEditDiffEnabled = true;
    copyFullResponse = true;
    editorMode = "vim";
    spellcheck = true;
    spinnerTipsEnabled = false;
    terminalProgressBarEnabled = true;
    theme = "auto";
    tui = "fullscreen";
  };
in
{
  nixpkgs.config.allowUnfreePackages = [ "claude-code" ];

  programs.claude-code = {
    enable = true;
    package = claude-code;
    enableMcpIntegration = true;
    mutableSettings = false;
    settings = lib.mkMerge [
      modelSettings
      harnessSettings
      cacheSettings
      contextManagementSettings
      tuiSettings
    ];
  };
}
