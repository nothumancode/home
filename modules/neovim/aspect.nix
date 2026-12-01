{
  flake.modules.homeManager.neovim = ./neovim.nix;
  perSystem = { config, pkgs, ... }: {
    packages.neovim = import ./package.nix pkgs;
    checks.neovim-standalone = pkgs.runCommand "test-neovim-standalone" { } ''
      export HOME="$TMPDIR/home"
      mkdir -p "$HOME"
      bin=${config.packages.neovim}/bin
      "$bin/nvim" --headless -i NONE '+lua if vim.v.errmsg ~= "" or vim.g.colors_name ~= "vercel" or vim.fn.exists(":Theme") ~= 2 or not pcall(require, "nixpkgs_completion") or vim.fn.executable("ty") ~= 1 then vim.cmd("cquit 1") end' '+qa!'
      touch "$out"
    '';
  };
}
