pkgs:
let
  profile = import ./profile.nix pkgs;
  runtime = pkgs.linkFarm "workstation-nvim-runtime" {
    colors = ./colors;
    "lua/home" = ./lua/home;
    "lua/nixpkgs_completion.lua" = profile.completion;
  };
in
pkgs.wrapNeovimUnstable pkgs.neovim-unwrapped {
  inherit (profile) plugins;
  wrapperArgs = [
    "--suffix"
    "PATH"
    ":"
    (pkgs.lib.makeBinPath profile.extraPackages)
  ];
  luaRcContent = ''
    vim.opt.runtimepath:prepend("${runtime}")
    ${profile.initLua}
  '';
}
