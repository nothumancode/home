pkgs: {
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
    # Search, Python servers, formatters and linters must also work outside the full home.
    fd
    ripgrep
    git
    lazygit
    ty
    taplo
    ruff
    shfmt
    prettier
    nixfmt
    stylua
    shellcheck
    statix
    deadnix
    yamllint
    actionlint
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

  initLua = builtins.readFile ./init.lua;
  completion = pkgs.writeText "nixpkgs_completion.lua" (
    ''
      local packages = 'path:${pkgs.path}#legacyPackages.${pkgs.stdenv.hostPlatform.system}'
    ''
    + builtins.readFile ./nixpkgs_completion.lua
  );
}
