{ lib, difftastic }:
{
  user.useConfigOnly = true;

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
    difftastic.cmd = ''${lib.getExe difftastic} "$LOCAL" "$REMOTE"'';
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
}
