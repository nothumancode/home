let
  workHost = "leadforensics.ghe.com";
in
{
  programs.git = {
    enable = true;

    settings = {
      # Default identity: personal github.com account.
      user = {
        name = "Tomas Roda";
        email = "rodat.dev@proton.me";
      };

      init.defaultBranch = "main";

      push = {
        default = "simple";
        autoSetupRemote = true; # first `git push` creates and tracks origin/<branch>
        followTags = true;
      };

      pull.rebase = true;

      fetch = {
        prune = true;
        pruneTags = true;
      };

      merge.conflictStyle = "zdiff3";

      rebase = {
        autoStash = true;
        autoSquash = true;
        updateRefs = true;
      };

      rerere.enabled = true;

      diff = {
        algorithm = "histogram";
        colorMoved = "default";
      };

      branch.sort = "-committerdate";
      tag.sort = "version:refname";
      column.ui = "auto";
      commit.verbose = true;
      help.autocorrect = "prompt";
    };

    # Work identity for any repo whose remote points at the GHE host.
    includes = [
      {
        condition = "hasconfig:remote.*.url:https://${workHost}/**";
        contents.user.email = "rodat@${workHost}";
      }
      {
        condition = "hasconfig:remote.*.url:git@${workHost}:*/**";
        contents.user.email = "rodat@${workHost}";
      }
    ];
  };

  programs.gh = {
    enable = true;
    settings.git_protocol = "https";
    gitCredentialHelper = {
      enable = true;
      hosts = [
        "https://github.com"
        "https://gist.github.com"
        "https://${workHost}"
      ];
    };
  };
}
