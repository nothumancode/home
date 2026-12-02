# logins [--setup]
#
# The logins this configuration's tools need on a machine: which are done, what depends on
# each, and the command for each missing one. It prints no credential. --setup then offers
# to run each missing login in turn. Exit status 1 while a login is missing.
#
# modules/workstation/aspect.nix sets doppler_project, doppler_configs, pi and codex (those
# two agents without their Doppler launcher) and puts the profile on PATH.

usage() {
  echo "usage: logins [--setup]"
  echo "Lists the logins the tools need on this machine and whether each is done;"
  echo "--setup offers to run the missing ones."
}

setup=0
case ${1:-} in
  --setup) setup=1 ;;
  -h | --help)
    usage
    exit 0
    ;;
  "") ;;
  *)
    usage >&2
    exit 2
    ;;
esac

names=() needs=() commands=() hints=() states=()
login() {
  names+=("$1") needs+=("$2") commands+=("$3") hints+=("$4")
}

login "Doppler" \
  "claude, pi and codex: each starts through 'doppler run' (project $doppler_project, configs ${doppler_configs// /, })" \
  "doppler login" \
  "It shows a link and a code. Answer n when it offers to open a browser on a machine without one."
login "Claude Code" \
  "claude" \
  "claude auth login" \
  "Needs Doppler first: claude starts through it. It shows a link; paste the code the page gives you."
login "GitHub" \
  "git over HTTPS to github.com (gh is the credential helper) and gh" \
  "gh auth login --hostname github.com --git-protocol https --web" \
  "It shows a one-time code for https://github.com/login/device."
login "Pi (radius)" \
  "the radius/* models (background compaction among them) and the radius MCP server" \
  "pi auth login radius --no-browser" \
  "Needs Doppler first: pi starts through it."
login "cns" \
  "reaching this machine from your other devices, and the cns MCP server" \
  "cns pair" \
  "It shows a code and waits: type 'cns pair CODE' on a device that is already paired."
login "Codex account" \
  "only OpenAI's own provider: the configured one uses a key from Doppler" \
  "codex login --device-auth" \
  ""

# ok, missing, optional, or what is wrong. The checks get no terminal: a tool that read
# it would swallow the answers typed for --setup.
state() {
  local config
  case $1 in
    Doppler)
      if [ -z "${DOPPLER_TOKEN:-}" ] && [ -z "$(doppler configure get token --plain 2>/dev/null)" ]; then
        echo missing
        return
      fi
      for config in $doppler_configs; do
        if ! timeout 20 doppler run --project "$doppler_project" --config "$config" -- true >/dev/null 2>&1; then
          echo "cannot read $doppler_project/$config"
          return
        fi
      done
      echo ok
      ;;
    "Claude Code")
      if claude auth status >/dev/null 2>&1; then echo ok; else echo missing; fi
      ;;
    GitHub)
      if gh auth token --hostname github.com >/dev/null 2>&1; then echo ok; else echo missing; fi
      ;;
    "Pi (radius)")
      if [ "$("$pi" auth check --provider radius --no-refresh 2>/dev/null)" = ready ]; then echo ok; else echo missing; fi
      ;;
    cns)
      # A list with a paired device in it.
      if [[ $(cns peers --json 2>/dev/null | tr -d '[:space:]') == "["?*"]" ]]; then echo ok; else echo missing; fi
      ;;
    "Codex account")
      if "$codex" login status >/dev/null 2>&1; then echo ok; else echo optional; fi
      ;;
  esac
}

report() {
  local i missing=0
  printf 'Logins for %s on %s\n\n' "$(id -un)" "$(uname -n)"
  for i in "${!names[@]}"; do
    printf '  %-9s %-14s %s\n' "${states[$i]}" "${names[$i]}" "${needs[$i]}"
    case ${states[$i]} in
      ok) ;;
      optional) printf '  %-9s %-14s run: %s\n' "" "" "${commands[$i]}" ;;
      *)
        printf '  %-9s %-14s run: %s\n' "" "" "${commands[$i]}"
        missing=1
        ;;
    esac
  done
  printf '\nEvery command shows a link and a code, so none needs a browser on this machine.\n'
  printf 'GitHub Enterprise: gh auth login --hostname HOST, then gh auth setup-git --hostname HOST.\n'
  return "$missing"
}

for i in "${!names[@]}"; do
  states+=("$(state "${names[$i]}" </dev/null)")
done

if [ "$setup" -eq 0 ]; then
  report
  exit
fi

report || true
if ! { : </dev/tty; } 2>/dev/null; then
  echo "logins: --setup needs a terminal; run the commands above yourself" >&2
  exit 1
fi
# Ctrl-C ends the login that is running, not this list.
trap : INT
for i in "${!names[@]}"; do
  case ${states[$i]} in ok | optional) continue ;; esac
  printf '\n%s (%s)\n' "${names[$i]}" "${needs[$i]}"
  if [ -n "${hints[$i]}" ]; then
    printf '%s\n' "${hints[$i]}"
  fi
  read -r -p "Run '${commands[$i]}' now? [Y/n/q] " answer </dev/tty || break
  case $answer in
    [qQ]*) break ;;
    [nN]*) continue ;;
  esac
  bash -c "${commands[$i]}" </dev/tty || echo "logins: '${commands[$i]}' ended with status $?"
  states[i]=$(state "${names[$i]}" </dev/null)
  printf '%s: %s\n' "${names[$i]}" "${states[$i]}"
done
trap - INT
echo
report
