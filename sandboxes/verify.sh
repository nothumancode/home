#!/usr/bin/env bash
# Checks an activated profile: every tool an agent sandbox needs starts. With --agents
# (and DOPPLER_TOKEN in the environment) it also asks each coding agent for a reply and
# checks the GitHub login, which is what "the agents work" means.
#
#   bash sandboxes/verify.sh [--agents]
set -uo pipefail

export PATH="$HOME/.nix-profile/bin:$PATH"
# Claude Code refuses its unattended mode as root outside a declared sandbox.
if [[ $(id -u) == 0 ]]; then
  export IS_SANDBOX=${IS_SANDBOX:-1}
fi

failed=0
report() {
  printf '%-4s %-8s %s\n' "$1" "$2" "$3"
  if [[ $1 != ok ]]; then
    failed=1
  fi
}

for tool in nix git gh doppler claude codex pi node python3 rg jq tmux; do
  if version=$("$tool" --version 2>/dev/null </dev/null | head -n 1) && [[ -n $version ]]; then
    report ok "$tool" "$version"
  else
    report FAIL "$tool" "does not start"
  fi
done

if [[ ${1:-} == --agents ]]; then
  if [[ -z ${DOPPLER_TOKEN:-} ]]; then
    report FAIL agents "--agents needs DOPPLER_TOKEN"
  else
    work=$(mktemp -d)
    cd "$work" || exit 1
    git init -q .
    # Usage: ask NAME COMMAND...: the agent must answer OK.
    ask() {
      local name=$1 started answer
      shift
      started=$(date +%s)
      answer=$("$@" </dev/null 2>/dev/null | tail -n 1)
      if [[ $answer == *OK* ]]; then
        report ok "$name" "answered in $(($(date +%s) - started)) s"
      else
        report FAIL "$name" "answered: ${answer:0:200}"
      fi
    }
    ask claude claude -p "Reply with exactly: OK"
    ask codex codex exec --skip-git-repo-check "Reply with exactly: OK"
    ask pi pi -p "Reply with exactly: OK"
    if logins=$(gh auth status 2>&1 | grep -c "Logged in") && ((logins > 0)); then
      report ok gh "logged in to $logins host(s)"
    else
      report FAIL gh "not logged in"
    fi
  fi
fi

exit "$failed"
