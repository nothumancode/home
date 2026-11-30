{
  config,
  lib,
  ...
}:

{
  programs = {
    git = {
      enable = true;
      lfs.enable = true;

      ignores = [
        ".DS_Store"
        "Thumbs.db"
        "*~"
        "*.swp"
        "*.swo"
        ".env.local"
        ".env.*.local"
        ".envrc.local"
      ];

      settings = {
        user = {
          name = "Tomas Roda";
          email = "rodat.dev@proton.me";
          useConfigOnly = true;
        };

        init.defaultBranch = "main";
        core.autocrlf = "input";
        commit.verbose = true;

        branch.sort = "-committerdate";
        tag.sort = "version:refname";

        fetch.prune = true;

        push = {
          default = "simple";
          autoSetupRemote = true;
        };

        rebase = {
          autoSquash = true;
          autoStash = true;
        };

        alias = {
          dft = "difftool";
        };

        diff = {
          algorithm = "histogram";
          colorMoved = "default";
          mnemonicPrefix = true;
          renames = true;
          tool = "difftastic";
        };

        difftool = {
          prompt = false;
          difftastic.cmd = ''${lib.getExe config.programs.difftastic.package} "$LOCAL" "$REMOTE"'';
        };

        pager.difftool = true;

        merge = {
          conflictStyle = "zdiff3";
          tool = "nvimdiff";
        };

        rerere = {
          enabled = true;
          autoupdate = true;
        };
      };
    };

    # Syntax-highlighted TTY pager; non-TTY git diff stays clean unified output for AI agents.
    delta = {
      enable = true;
      enableGitIntegration = true;
      options = {
        navigate = true;
        line-numbers = true;
        hyperlinks = true;
      };
    };

    # Installed for difft and git difftool (git dft) alongside delta's TTY pager.
    difftastic.enable = true;

    lazygit = {
      enable = true;
      settings = {
        disableStartupPopups = true;
        notARepository = "quit";
        gui.nerdFontsVersion = "";
        git.pagers = [
          {
            colorArg = "always";
            pager = "delta --paging=never";
          }
        ];
      };
    };

    # Logins are per machine: `gh auth login`, and for the enterprise host
    # `gh auth login --hostname <host>` plus `gh auth setup-git --hostname <host>`.
    gh = {
      enable = true;

      gitCredentialHelper = {
        enable = true;
        hosts = [
          "https://github.com"
          "https://gist.github.com"
        ];
      };

      settings = {
        editor = "nvim";
        git_protocol = "https";
        prompt = "enabled";
        aliases = {
          co = "pr checkout";
          pc = "pr create";
          prc = "pr checks";
          pv = "pr view";
          rv = "repo view";
        };
      };
    };
  };
}
