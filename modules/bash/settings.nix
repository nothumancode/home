# Bash preferences consumed by Home Manager and the standalone rcfile.
{
  historySize = 50000;
  historyFileSize = 200000;
  historyControl = [
    "ignoreboth"
    "erasedups"
  ];
  historyIgnore = [
    "ls"
    "ll"
    "la"
    "lt"
    "lla"
    "cd"
    "pwd"
    "exit"
    "clear"
    "fg"
    "bg"
  ];

  shellOptions = [
    "histappend"
    "checkwinsize"
    "extglob"
    "globstar"
    "checkjobs"
    "cdspell"
    "dirspell"
  ];

  shellAliases = {
    gs = "git status -sb";
    gc = "git commit -m";
    gp = "git push";
    gd = "git diff";
    gds = "git diff --staged";
    gl = "git log --oneline --graph --decorate -20";
  };
}
