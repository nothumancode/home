# Plain Vim: no language servers, just vim-sensible (the module's default) and the catppuccin theme.
{ config, pkgs, ... }:
{
  programs.vim = {
    enable = true;
    defaultEditor = true; # EDITOR and VISUAL
    # The module defaults to vim-full (GUI, Lua, Perl, Python, Ruby): ~550 MiB against ~96.
    packageConfigurable = pkgs.vim;
    plugins = [ pkgs.vimPlugins.catppuccin-vim ];

    # Spaces, 4 wide, unless a filetype below says otherwise. Makefiles and Go
    # keep their tabs through their own ftplugins.
    settings = {
      expandtab = true;
      shiftwidth = 4;
      tabstop = 4;
    };

    extraConfig = ''
      let mapleader = " "
      set softtabstop=4 shiftround
      set splitright splitbelow

      " Turn ftplugins on before the autocmd below, so it runs after them and wins.
      filetype plugin indent on
      autocmd FileType bash,css,html,javascript,javascriptreact,json,jsonc,lua,markdown,nix,scss,sh,toml,typescript,typescriptreact,yaml,zsh
        \ setlocal shiftwidth=2 tabstop=2 softtabstop=2

      set termguicolors
      colorscheme catppuccin_${config.catppuccin.flavor}

      " This vim has no built-in clipboard: route "+ and "* through wl-copy/wl-paste
      " (WSLg). Adapted from :help clipboard-providers-wsl.
      function! s:WlCopy(reg, type, lines) abort
        silent call system('wl-copy', a:lines)
      endfunction
      function! s:WlPaste(reg) abort
        silent let l:lines = systemlist('wl-paste --no-newline')
        return ["", map(l:lines, {_, v -> trim(v, "\r", 2)})]
      endfunction
      let v:clipproviders['wslclip'] = {
        \ 'available': {-> executable('wl-copy') && executable('wl-paste')},
        \ 'copy': {'+': function('s:WlCopy'), '*': function('s:WlCopy')},
        \ 'paste': {'+': function('s:WlPaste'), '*': function('s:WlPaste')},
        \ }
      set clipmethod^=wslclip
    '';
  };
}
