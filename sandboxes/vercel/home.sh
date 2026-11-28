#!/usr/bin/env bash
# The agent profile as a Vercel Sandbox snapshot, and sandboxes started from it.
#
#   sandboxes/vercel/home.sh build [--rev COMMIT | --path STORE_PATH]
#   sandboxes/vercel/home.sh run SNAPSHOT_ID [--agents]
#
# `build` starts a sandbox from Vercel's bare Ubuntu image, runs bootstrap.sh in it as its
# `ubuntu` account (profile agent-vercel) and snapshots the disk; it prints the snapshot
# ID. `run` starts a sandbox from the snapshot, runs verify.sh in it and removes it.
#
# The snapshot holds no secret. `run --agents` sends the Doppler token of this machine
# (`doppler configure get token --plain`) on the standard input of the one command, so it
# is in no command line, environment default or snapshot.
#
# Needs the `sandbox` CLI (npm: sandbox) and a Vercel login. VERCEL_SCOPE and
# VERCEL_PROJECT select the team and project when the directory is not linked.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
repo=$(cd "$here/../.." && pwd)

scope=()
if [[ -n ${VERCEL_SCOPE:-} ]]; then
  scope+=(--scope "$VERCEL_SCOPE")
fi
if [[ -n ${VERCEL_PROJECT:-} ]]; then
  scope+=(--project "$VERCEL_PROJECT")
fi
sbx() {
  local command=$1
  shift
  sandbox "$command" ${scope[@]+"${scope[@]}"} "$@"
}

action=${1:-}
shift || true
case "$action" in
  build)
    name=home-build-$(date +%s)
    sbx create --name "$name" --image vercel/sandbox/ubuntu --vcpus 4 --timeout 30m --non-persistent --silent
    trap 'sbx remove "$name" >/dev/null 2>&1 || true' EXIT
    sbx copy "$repo/bootstrap.sh" "$name:/tmp/bootstrap.sh"
    sbx copy "$repo/sandboxes/verify.sh" "$name:/tmp/verify.sh"
    sbx exec "$name" -- bash /tmp/bootstrap.sh --warm "$@"
    sbx exec "$name" -- bash /tmp/verify.sh
    sbx snapshot "$name" --stop
    ;;
  run)
    snapshot=${1:?usage: home.sh run SNAPSHOT_ID [--agents]}
    shift
    name=home-run-$(date +%s)
    sbx create --name "$name" --snapshot "$snapshot" --timeout 15m --non-persistent --silent
    trap 'sbx remove "$name" >/dev/null 2>&1 || true' EXIT
    sbx copy "$repo/sandboxes/verify.sh" "$name:/tmp/verify.sh"
    if [[ ${1:-} == --agents ]]; then
      doppler configure get token --plain |
        sbx exec --stdin "$name" -- bash -c \
          'IFS= read -r DOPPLER_TOKEN; export DOPPLER_TOKEN; exec bash /tmp/verify.sh --agents </dev/null'
    else
      sbx exec "$name" -- bash /tmp/verify.sh
    fi
    ;;
  *)
    sed -n '2,7p' "$0" | sed 's/^# \{0,1\}//'
    exit 1
    ;;
esac
