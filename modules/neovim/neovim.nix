{ pkgs, ... }:
let
  profile = import ./profile.nix pkgs;
in

{
  programs.neovim = {
    enable = true;
    defaultEditor = true;
    viAlias = true;
    vimAlias = true;
    vimdiffAlias = true;
    # The configuration is pure Lua with no remote plugins, so no provider hosts.
    withNodeJs = false;
    withPython3 = false;

    inherit (profile) plugins extraPackages initLua;
  };

  xdg.configFile = {
    "nvim/colors/vercel.lua".source = ./colors/vercel.lua;
    # theme, editor, languages, terminals and :checkhealth home, required by init.lua.
    "nvim/lua/home".source = ./lua/home;
    "nvim/lua/nixpkgs_completion.lua".source = profile.completion;
  };

  # Shared editor defaults (~/.editorconfig), read by Neovim and the formatters.
  editorconfig = {
    enable = true;
    settings = {
      "*" = {
        charset = "utf-8";
        end_of_line = "lf";
        insert_final_newline = true;
        trim_trailing_whitespace = true;
        indent_style = "space";
        indent_size = 2;
      };
      "*.{py,pyi,rs}" = {
        indent_size = 4;
      };
      "{Makefile,*.mk,*.go,go.mod,go.sum}" = {
        indent_style = "tab";
        indent_size = 4;
      };
      "*.md" = {
        trim_trailing_whitespace = false;
      };
    };
  };
}
