{
  lib,
  pkgs,
  fzfPackage ? null,
  enableZoxide ? false,
}:
''
  if [[ -t 0 && -t 1 && ''${TERM:-dumb} != dumb && -z ''${BLE_DISABLE:-} && -z ''${CI:-} && -z ''${PI_CODING_AGENT:-}''${CODEX_SANDBOX:-}''${CLAUDECODE:-} ]]; then
    PS1='\[\e[1m\]▲\[\e[0m\] \[\e[94m\]\w\[\e[0m\]\n\[\e[35m\]❯\[\e[0m\] '

    if [[ -v BLE_VERSION ]] || source "${pkgs.blesh}/share/blesh/ble.sh" --attach=prompt; then
      ${lib.optionalString (fzfPackage != null) ''
        _ble_contrib_fzf_base="${fzfPackage}/share/fzf"
        ble-import -d integration/fzf-completion
        ble-import -d integration/fzf-key-bindings
      ''}
      ${lib.optionalString enableZoxide ''
        ble-import -d integration/zoxide
      ''}
      ble-bind -f up   'history-search-backward immediate-accept:point=end:hide-status'
      ble-bind -f down 'history-search-forward immediate-accept:point=end:hide-status'
    fi
  fi
''
