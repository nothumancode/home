{ inputs, pkgs, ... }:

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

    # Language servers live only on Neovim's PATH; formatters, linters and the Python
    # servers (ty, ruff) are global (packages.nix), as are fd, ripgrep and git.
    extraPackages = with pkgs; [
      bash-language-server
      gopls
      lua-language-server
      marksman
      nil
      typescript # tsserver for typescript-language-server
      typescript-language-server
      vscode-langservers-extracted
      yaml-language-server
    ];

    plugins = with pkgs.vimPlugins; [
      blink-cmp
      friendly-snippets
      conform-nvim
      mini-nvim
      nvim-lint
      nvim-lspconfig
      nvim-treesitter-context
      nvim-treesitter-textobjects # queries for mini.ai's function/class/block text objects
      SchemaStore-nvim
      which-key-nvim
      (nvim-treesitter.withPlugins (
        p: with p; [
          bash
          css
          diff
          dockerfile
          git_config
          git_rebase
          gitcommit
          gitignore
          go
          gomod
          gosum
          html
          javascript
          jsdoc
          json
          lua
          luadoc
          make
          markdown
          markdown_inline
          nix
          python
          query
          regex
          rust
          sql
          toml
          tsx
          typescript
          vim
          vimdoc
          xml
          yaml
        ]
      ))
    ];

    initLua = builtins.readFile ./neovim/init.lua;
  };

  xdg.configFile = {
    "nvim/colors/vercel.lua".source = ./neovim/colors/vercel.lua;
    # theme, editor, languages, terminals and :checkhealth home, required by init.lua.
    "nvim/lua/home".source = ./neovim/lua/home;
    "nvim/lua/nixpkgs_completion.lua".text = ''
      local packages = 'path:${inputs.nixpkgs}#legacyPackages.${pkgs.stdenv.hostPlatform.system}'
    ''
    + builtins.readFile ./neovim/nixpkgs_completion.lua;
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
