{ config, lib, pkgs, ... }:
let
  nixvimCfg = config.programs.nixvim;
  flakeDir = "${config.xdg.configHome}/home-manager";

  # tsserver resolves a plugin by name from <location>/node_modules/<name>.
  bunScriptsTsserverPlugin = pkgs.runCommand "tsserver-bun-scripts" { } ''
    dir=$out/node_modules/tsserver-bun-scripts
    mkdir -p $dir
    cp ${./nixvim/tsserver-bun-scripts/index.js} $dir/index.js
    echo '{ "name": "tsserver-bun-scripts", "main": "index.js" }' > $dir/package.json
  '';

  # Indentation per language convention (PEP 8, rustfmt, Prettier, Google shell
  # style, nixfmt). Set in after/ftplugin so it overrides the runtime's ftplugins;
  # a project's .editorconfig is applied after that and still wins.
  indentFiletypes = {
    "2" = [
      "bash" "css" "html" "javascript" "javascriptreact" "json" "jsonc" "lua"
      "markdown" "nix" "scss" "sh" "toml" "typescript" "typescriptreact" "yaml" "zsh"
    ];
    "4" = [ "python" "rust" ];
  };
  indentFiles = lib.concatMapAttrs (
    width: filetypes:
    lib.genAttrs' filetypes (ft: lib.nameValuePair "after/ftplugin/${ft}.lua" {
      text = ''
        vim.bo.expandtab = true
        vim.bo.shiftwidth = ${width}
        vim.bo.tabstop = ${width}
        vim.bo.softtabstop = ${width}
      '';
    })
  ) indentFiletypes;
in
{
  programs.nixvim = {
    enable = true;
    viAlias = true;
    vimAlias = true;

    # Use Home Manager's pkgs instead of a second nixpkgs instance. flake.nix
    # makes nixvim follow our nixpkgs, so this is the same nixpkgs either way;
    # saying so explicitly silences nixvim's `follows` warning.
    nixpkgs.useGlobalPackages = true;

    # disable nixvim manpages
    enableMan = false;

    # bake init.lua into the wrapper instead of ~/.config/nvim, so a stray
    # unwrapped nvim on PATH does not load a config it has no plugins for
    wrapRc = true;

    # No Perl, Node, Python or Ruby hosts for remote plugins: none of the
    # plugins here is one, and the hosts cost ~55 MiB. This only drops the
    # :perl, :python3 and :ruby commands.
    withPerl = false;
    withNodeJs = false;
    withPython3 = false;
    withRuby = false;

    colorschemes.catppuccin.enable = true;
    plugins.lualine.enable = true;

    clipboard.providers.wl-copy.enable = true;

    globals = {
      mapleader = " ";
      maplocalleader = " ";
    };

    opts = {
      # Spaces, 4 wide, unless a filetype below says otherwise. Makefiles and Go
      # keep their tabs through their own ftplugins.
      expandtab = true;
      shiftwidth = 4;
      tabstop = 4;
      softtabstop = 4;
      shiftround = true;

      # new splits open to the right / below the current window
      splitright = true;
      splitbelow = true;

      # keep room for diagnostic signs so text does not shift
      signcolumn = "yes";
    };

    extraFiles = indentFiles // {
      "lua/standalone_scripts/uv.lua".source = ./nixvim/lua/standalone_scripts/uv.lua;
      "lua/standalone_scripts/bun.lua".source = ./nixvim/lua/standalone_scripts/bun.lua;
      "lua/schemastore_toml.lua".source = ./nixvim/lua/schemastore_toml.lua;
    };

    extraConfigLua = ''
      require('standalone_scripts.uv').setup()
      require('standalone_scripts.bun').setup()
    '';

    # Tools the plugins and language servers call. Listed first on nvim's PATH.
    extraPackages = with pkgs; [
      ripgrep # picker: grep
      fd # picker: files
      shellcheck # bashls: diagnostics
      shfmt # formatter: shell
      nixfmt # formatter: nix
      prettierd # formatter: js/ts, json, yaml, markdown, css, html
    ];
    # Fallbacks only: a uv or bun you install yourself (mise, a devshell) wins.
    extraPackagesAfter = with pkgs; [
      uv
      bun
    ];

    # Syntax highlighting and indentation from tree-sitter grammars built by Nix.
    plugins.treesitter = {
      enable = true;
      highlight.enable = true;
      indent.enable = true;
      grammarPackages = with nixvimCfg.plugins.treesitter.package.builtGrammars; [
        bash
        css
        diff
        gitcommit
        html
        javascript
        jsdoc
        json
        lua
        luadoc
        markdown
        markdown_inline
        nix
        python
        query
        regex
        rust
        toml
        tsx
        typescript
        vim
        vimdoc
        yaml
      ];
    };

    # Default configs (cmd, filetypes, root markers) for the servers below.
    plugins.lspconfig.enable = true;
    # SchemaStore catalog for jsonls and yamlls (package.json, GitHub workflows,
    # docker-compose, ...); also turns on jsonls validation.
    plugins.schemastore.enable = true;

    lsp = {
      documentColor.enable = true;
      documentColor.activate = true;

      inlayHints.enable = true;
      inlayHints.activate = true;

      inlineCompletion.enable = true;
      inlineCompletion.activate = true;

      onTypeFormatting.enable = true;
      onTypeFormatting.activate = true;

      keymaps = [
        { key = "gd"; lspBufAction = "definition"; options.desc = "Go to definition"; }
        { key = "<leader>cr"; lspBufAction = "rename"; options.desc = "Rename symbol"; }
        { key = "<leader>ca"; lspBufAction = "code_action"; options.desc = "Code action"; }
      ];

      servers = {
        # Python: types and completion from basedpyright, lint/format from ruff.
        # Uses the project's .venv; PEP 723 scripts get their uv environment
        # (see nixvim/lua/standalone_scripts/uv.lua).
        basedpyright = {
          enable = true;
          config = {
            root_dir.__raw = "function(...) return require('standalone_scripts.uv').root_dir(...) end";
            before_init.__raw = "function(...) return require('standalone_scripts.uv').before_init(...) end";
          };
        };
        ruff.enable = true;

        # TypeScript / JavaScript, including self-contained Bun scripts
        # (see nixvim/lua/standalone_scripts/bun.lua).
        # typescript-language-server rather than vtsls: same tsserver
        # underneath, without vtsls's own copy of Node (~230 MiB less).
        ts_ls = {
          enable = true;
          config = {
            # lspconfig's ts_ls cmd ignores cmd_env, which the plugin below
            # reads; same command (a project's own server first), with it.
            cmd.__raw = ''
              function(dispatchers, config)
                local cmd = 'typescript-language-server'
                local local_cmd = config.root_dir and vim.fs.joinpath(config.root_dir, 'node_modules/.bin', cmd)
                if local_cmd and vim.fn.executable(local_cmd) == 1 then
                  cmd = local_cmd
                end
                return vim.lsp.rpc.start({ cmd, '--stdio' }, dispatchers, { cwd = config.cmd_cwd, env = config.cmd_env })
              end
            '';
            cmd_env.NVIM_BUN_SCRIPTS_DIR.__raw = "require('standalone_scripts.bun').dir";
            init_options.plugins = [
              {
                name = "tsserver-bun-scripts";
                location = "${bunScriptsTsserverPlugin}";
                languages = [ "javascript" "javascriptreact" "typescript" "typescriptreact" ];
              }
            ];
          };
        };

        # Rust is rare here, so nothing is installed for it (a toolchain and
        # rust-analyzer were ~1.8 GiB). rust-analyzer starts when a devshell or
        # rustup puts it on PATH, e.g. `nix shell nixpkgs#rust-analyzer
        # nixpkgs#cargo nixpkgs#rustc nixpkgs#rustfmt`.
        rust_analyzer = {
          enable = true;
          package = null;
        };

        # JS/TS lint (correctness rules) with no project config needed. lspconfig
        # only starts it beside an .oxlintrc or an oxlint dependency, so fall
        # back to the project, repo or file directory. A project's own oxlint
        # in node_modules still wins.
        oxlint = {
          enable = true;
          config.root_dir.__raw = ''
            function(bufnr, on_dir)
              on_dir(vim.fs.root(bufnr, { '.oxlintrc.json', 'package.json', '.git' })
                or vim.fs.dirname(vim.api.nvim_buf_get_name(bufnr)))
            end
          '';
        };

        bashls.enable = true;

        # Nix, with completion for nixpkgs and for this Home Manager config's options.
        nixd = {
          enable = true;
          config.settings.nixd = {
            nixpkgs.expr = ''import (builtins.getFlake "${flakeDir}").inputs.nixpkgs { }'';
            options.home-manager.expr = ''(builtins.getFlake "${flakeDir}").homeConfigurations."${config.home.username}".options'';
            formatting.command = [ "nixfmt" ];
          };
        };

        # Markdown links, headings and references. markdown-oxide rather than
        # marksman, which needs the .NET runtime (~90 MiB more).
        markdown_oxide.enable = true;
        # Markdown lint; settings in modules/dev-tools.nix (rumdl.toml).
        rumdl.enable = true;

        # Schema-aware completion, hover and validation. A schema is picked from,
        # in order: a reference in the file itself, then the SchemaStore catalog
        # by file name (package.json, Cargo.toml, GitHub workflows, ...).
        #   JSON:  "$schema": "https://..."              (jsonls)
        #   YAML:  # yaml-language-server: $schema=https://...   (yamlls)
        #   TOML:  #:schema https://...                  (taplo, first line)
        # Catalogs come from plugins.schemastore (JSON/YAML) and its bundled
        # catalog via nixvim/lua/schemastore_toml.lua (TOML).
        jsonls.enable = true;
        yamlls.enable = true;
        taplo = {
          enable = true;
          config = {
            # taplo ignores files outside a workspace, so a lone .toml with no
            # .git/.taplo.toml above it got no schema. Fall back to its directory.
            root_dir.__raw = ''
              function(bufnr, on_dir)
                on_dir(vim.fs.root(bufnr, { '.taplo.toml', 'taplo.toml', '.git' })
                  or vim.fs.dirname(vim.api.nvim_buf_get_name(bufnr)))
              end
            '';
            # Schemas by file name (pyproject.toml, Cargo.toml, ...) from the
            # SchemaStore catalog; see nixvim/lua/schemastore_toml.lua. taplo
            # cannot parse remote catalogs, so it is given none to fetch.
            settings.evenBetterToml.schema = {
              enabled = true;
              catalogs.__raw = "{}"; # sent as []; a Nix [ ] is dropped
              associations.__raw = "require('schemastore_toml').associations()";
            };
          };
        };
      };
    };

    # Formatters, run on save. They read project config (pyproject.toml,
    # .prettierrc, rustfmt.toml, .editorconfig); other filetypes fall back to
    # the language server's formatter. :FormatDisable / :FormatEnable (add !
    # for the current buffer only) or <leader>cF to toggle.
    plugins.conform-nvim = {
      enable = true;
      settings = {
        formatters_by_ft =
          let
            prettier = [ "prettierd" ];
          in
          {
            python = [ "ruff_organize_imports" "ruff_format" ];
            # Only when a toolchain provides rustfmt; otherwise conform would
            # warn on the first save of a Rust file.
            rust.__raw = "function() return vim.fn.executable('rustfmt') == 1 and { 'rustfmt' } or {} end";
            sh = [ "shfmt" ];
            bash = [ "shfmt" ];
            nix = [ "nixfmt" ];
            toml = [ "taplo" ];
            javascript = prettier;
            javascriptreact = prettier;
            typescript = prettier;
            typescriptreact = prettier;
            json = prettier;
            jsonc = prettier;
            yaml = prettier;
            markdown = prettier;
            css = prettier;
            scss = prettier;
            html = prettier;
          };
        default_format_opts.lsp_format = "fallback";
        format_on_save.__raw = ''
          function(bufnr)
            if vim.g.disable_autoformat or vim.b[bufnr].disable_autoformat then
              return
            end
            return { timeout_ms = 1000 }
          end
        '';
      };
    };

    userCommands = {
      FormatDisable = {
        desc = "Disable format on save (! for this buffer only)";
        bang = true;
        command.__raw = ''
          function(args)
            if args.bang then
              vim.b.disable_autoformat = true
            else
              vim.g.disable_autoformat = true
            end
          end
        '';
      };
      FormatEnable = {
        desc = "Enable format on save (! for this buffer only)";
        bang = true;
        command.__raw = ''
          function(args)
            if args.bang then
              vim.b.disable_autoformat = false
            else
              vim.g.disable_autoformat = false
            end
          end
        '';
      };
    };

    diagnostic.settings = {
      virtual_text = true;
      severity_sort = true;
    };

    # Completion menu: LSP (libraries included), paths, snippets, buffer words.
    # The selected item is also previewed inline as ghost text.
    # <C-space> open, <C-n>/<C-p> move, <Tab> or <C-y> accept, <C-e> close.
    # <Tab> accepts whatever suggestion is showing: the menu's selected (or
    # first) item, else the inline ghost-text completion (lsp.inlineCompletion);
    # with neither, it jumps to the next snippet field or inserts a tab.
    plugins.blink-cmp = {
      enable = true;
      settings = {
        keymap = {
          preset = "default";
          "<Tab>" = [
            "select_and_accept"
            { __raw = "function() return vim.lsp.inline_completion.get() end"; }
            "snippet_forward"
            "fallback"
          ];
        };
        completion.documentation.auto_show = true;
        completion.ghost_text.enabled = true;
        signature.enabled = true;
        sources.default = [ "lsp" "path" "snippets" "buffer" ];
      };
    };

    # File explorer (replaces netrw, so `nvim .` opens it too) and fuzzy pickers.
    # In either, <C-v> opens the selection in a vertical split, <C-s> in a
    # horizontal one.
    plugins.snacks = {
      enable = true;
      settings = {
        explorer.enabled = true;
        picker.enabled = true;
      };
    };

    plugins.which-key = {
      enable = true;
      settings.spec = [
        { __unkeyed-1 = "<leader>f"; group = "find"; }
        { __unkeyed-1 = "<leader>c"; group = "code"; }
        { __unkeyed-1 = "<leader>w"; group = "windows"; }
      ];
    };

    keymaps =
      let
        snacks = key: lua: desc: {
          mode = "n";
          inherit key;
          action.__raw = "function() Snacks.${lua} end";
          options.desc = desc;
        };
        cmd = key: action: desc: {
          mode = "n";
          inherit key action;
          options.desc = desc;
        };
      in
      [
        (snacks "<leader>e" "explorer()" "File explorer")
        (snacks "<leader><space>" "picker.files()" "Find files")
        (snacks "<leader>ff" "picker.files()" "Find files")
        (snacks "<leader>fg" "picker.grep()" "Grep")
        (snacks "<leader>fb" "picker.buffers()" "Buffers")
        (snacks "<leader>fr" "picker.recent()" "Recent files")
        (snacks "<leader>fs" "picker.lsp_symbols()" "Symbols")
        (snacks "<leader>fd" "picker.diagnostics()" "Diagnostics")
        (snacks "<leader>fh" "picker.help()" "Help")

        {
          mode = [ "n" "v" ];
          key = "<leader>cf";
          action.__raw = "function() require('conform').format({ async = true }) end";
          options.desc = "Format buffer/selection";
        }
        {
          mode = "n";
          key = "<leader>cF";
          action.__raw = ''
            function()
              vim.g.disable_autoformat = not vim.g.disable_autoformat
              vim.notify('Format on save ' .. (vim.g.disable_autoformat and 'disabled' or 'enabled'))
            end
          '';
          options.desc = "Toggle format on save";
        }

        (cmd "<leader>|" "<cmd>vsplit<cr>" "Split right")
        (cmd "<leader>-" "<cmd>split<cr>" "Split below")
        (cmd "<leader>wc" "<cmd>close<cr>" "Close window")
        (cmd "<leader>wo" "<cmd>only<cr>" "Close other windows")
        (cmd "<leader>w=" "<C-w>=" "Equalize window sizes")
        (cmd "<C-h>" "<C-w>h" "Window left")
        (cmd "<C-j>" "<C-w>j" "Window below")
        (cmd "<C-k>" "<C-w>k" "Window above")
        (cmd "<C-l>" "<C-w>l" "Window right")
      ];
  };
}
