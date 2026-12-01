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

  # The wrappers carry the agent's version: the Home Manager modules gate settings on it.
  piWrapped = pkgs.writeShellApplication {
    name = "pi";
    passthru = { inherit (llmAgents.pi) version; };
    runtimeInputs = [ pkgs.doppler ];
    text = ''
      ${lib.getExe pkgs.doppler} run \
        --project default \
        --config dev_pi \
        -- \
        ${lib.getExe llmAgents.pi} "$@"
    '';
  };

  codexWrapped = pkgs.writeShellApplication {
    name = "codex";
    passthru = { inherit (llmAgents.codex) version; };
    runtimeInputs = [ ];
    text = ''
      ${lib.getExe pkgs.doppler} run \
        --project default \
        --config dev_codex \
        -- \
        ${lib.getExe llmAgents.codex} "$@"
    '';
  };

  jsonFormat = pkgs.formats.json { };
  defaultProvider = "chatgpt";
  defaultModel = "gpt-6.2-astra";
  defaultThinkingLevel = "xhigh";

  openTuiDefaults = jsonFormat.generate "pi-open-tui.json" {
    enabled = true;
    header = true;
    inlineFooter = false;
    copyButtons = true;
    settingsLanguage = "en";
    cursorStyle = "block";
    icons.mode = "unicode";
    footerSegments = {
      cwd = true;
      hostname = false;
      sessionName = false;
      gitBranch = true;
      gitStatus = true;
      gitCommit = false;
      runtime = true;
      context = true;
      contextBar = true;
      tokens = true;
      cost = true;
      liveTps = true;
      extensionSegments = true;
      extensionStatuses = true;
      capitalizeProviderName = true;
      nerdIconSpacing = false;
    };
    telemetry = {
      enabled = false;
      tps = true;
      ttft = true;
      duration = true;
      tokens = true;
      stalls = true;
      cost = true;
    };
    thinkingPeek.lines = 1;
    toolView = {
      mode = "compact";
      extensionTools = true;
      exclude = [ ];
    };
  };
in
{
  programs = {
    claude-code = {
      enable = true;
      package = llmAgents.claude-code;
      enableMcpIntegration = true;
      mutableSettings = true;
      settings = {
        env = {
          CLAUDE_CODE_IDLE_COMPACT_MIN_TOKENS = "100000";
        };
        permissions = {
          defaultMode = "auto";
        };
        defaultModel = "claude-opus-5-5";
        modelSettings = {
          "claude-fable-5-2" = {
            effortLevel = "high";
          };
          "claude-opus-5-5" = {
            effortLevel = "xhigh";
          };
        };
        promptCacheTtl = "1h";
        subagentPromptCacheTtl = "1h";
        enableWorkflows = true;
        advisor = "fable";
        autoCompactEnabled = true;
        autoCompactWindow = 400000;
        idleCompaction = true;
        awaySummaryEnabled = true;
        autoMemoryEnabled = true;
        theme = "dark";
        tui = "fullscreen";
        outputStyle = "Concise";
        effortLevel = "high";
        spinnerTipsEnabled = false;
        showThinkingSummaries = true;
        showTurnDuration = true;
        terminalProgressBarEnabled = true;
        copyOnSelect = true;
        autoScrollEnabled = true;
        bashEditDiffEnabled = true;
        skipDangerousModePermissionPrompt = true;
        attribution = {
          commit = "";
          pr = "";
          sessionUrl = false;
        };
        channelsEnabled = true;
        extraKnownMarketplaces = {
          "claude-mods" = {
            source = {
              source = "git";
              url = "https://github.com/thehumanworks/claude-mods.git";
            };
          };
        };
        enabledPlugins = {
          "async-compaction@claude-mods" = true;
          "efficiency@claude-mods" = true;
          "handoff@claude-mods" = true;
          "output-shaper@claude-mods" = true;
          "turn-stats@claude-mods" = true;
        };
      };
    };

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

    pi-coding-agent = {
      enable = true;
      mutableSettings = true;
      package = piWrapped;

      extraPackages = [ pkgs.bun ];

      settings = {
        inherit defaultModel defaultProvider defaultThinkingLevel;
        enabledModels = [
          "chatgpt/gpt-6.2-sol"
          "chatgpt/gpt-6.2-astra"
          "chatgpt/gpt-6.1-terra"
          "chatgpt/gpt-daybreak-blue-latest"
          "radius/recursive/flint"
          "radius/glm-5.3-flash"
          "radius/gemini-4-neon"
        ];
        modelThinkingLevels = {
          "chatgpt/gpt-6.2-astra" = "xhigh";
          "chatgpt/gpt-6.2-sol" = "xhigh";
          "chatgpt/gpt-daybreak-blue-latest" = "xhigh";
          "radius/glm-5.3-flash" = "max";
          "radius/gemini-4-neon" = "high";
        };
        enableInstallTelemetry = false;
        quietStartup = true;
        collapseChangelog = true;
        hideThinkingBlock = true;
        showCacheMissNotices = true;
        transport = "auto";
        defaultProjectTrust = "always";
        codemode = {
          mode = "only";
        };
        terminal.showTerminalProgress = true;
        advisorModel = "chatgpt/gpt-6.2-astra";
        packages = [
          "npm:pi-open-tui"
          "npm:pi-acp-provider"
          "npm:@nothumanwork/pi-worktree"
          "npm:@nothumanwork/pi-fast"
          "npm:@nothumanwork/pi-remote"
          "npm:@nothumanwork/pi-background-compaction"
          "npm:@nothumanwork/pi-idle-compaction"
        ];
        backgroundCompaction = {
          enabled = true;
          model = "radius/recursive/flint";
        };
        idleCompaction = {
          enabled = true;
          tokenThreshold = 100000;
          idleMinutes = 5;
        };
        fast = {
          ultrafastModels = [ "gpt-6.2-sol" ];
        };
      };

      models = {
        "$schema" = "https://pi.dev/schemas/models.schema.json";
        providers = {
          chatgpt = {
            baseUrl = "https://codex.tomasroda.com/v1";
            api = "openai-responses";
            apiKey = "\${CODEX_GATEWAY_TOKEN}";
            authHeader = true;
            modelOverrides = {
              "gpt-6.2-astra".contextWindow = 500000;
              "gpt-6.2-sol".contextWindow = 500000;
              "gpt-6.1-terra".contextWindow = 1000000;
              "gpt-daybreak-blue-latest".contextWindow = 500000;
            };
            models =
              map
                (id: {
                  inherit id;
                  reasoning = true;
                  thinkingLevelMap = {
                    off = if id == "gpt-6.1-terra" then "none" else null;
                    minimal = null;
                    xhigh = "xhigh";
                    max = "max";
                  };
                })
                [
                  "gpt-daybreak-blue-latest"
                  "gpt-6.1-terra"
                  "gpt-6.2-sol"
                  "gpt-6.2-astra"
                ];
          };
          openai.modelOverrides = {
            "gpt-6.2-astra".contextWindow = 500000;
            "gpt-6.2-sol".contextWindow = 500000;
          };
          radius.modelOverrides = {
            "gemini-4-neon".contextWindow = 500000;
          };
          vercel-ai-gateway.modelOverrides = {
            "google/gemini-4-neon".contextWindow = 600000;
          };
        };
      };
    };

    # brain indexes agent sessions; installHooks runs `brain install` at every switch, which
    # adds its hooks to each agent's own (mutable) settings and leaves other hooks alone.
    brain = {
      enable = true;
      installHooks = true;
    };
  };

  # Pi's MCP servers and its open-tui.json defaults.
  home = {
    file.".pi/agent/mcp.json".text = builtins.toJSON {
      mcpServers = {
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
        radius = {
          type = "http";
          url = "https://radius.pi.dev/mcp";
          auth = {
            provider = "radius";
          };
        };
      };
    };

    # Keep open-tui.json writable for live TUI toggles while seeding defaults on new machines.
    activation.piOpenTuiSettings = lib.hm.dag.entryAfter [ "linkGeneration" ] (
      lib.hm.generators.mkImpureConfigMerger {
        inherit pkgs;
        format = "json";
        empty = "{}";
        mode = "600";
        path = "${config.programs.pi-coding-agent.configDir}/open-tui.json";
        staticSettings = openTuiDefaults;
        jqOperation = "$static * $dynamic";
      }
    );
  };
}
