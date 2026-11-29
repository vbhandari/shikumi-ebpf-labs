#!/usr/bin/env bash
set -euo pipefail
set -o noclobber
. "$(dirname -- "${BASH_SOURCE[0]}")/../../bin/lib.sh"
. "$(dirname -- "${BASH_SOURCE[0]}")/scope.sh"

work="$LAB_HOME/12.1"
fifo="$work/host-trigger.fifo"
child=""
collector=""
owns_fifo=0

finish() {
  if (( owns_fifo )) && [[ -n "$child" && -p "$fifo" ]]; then
    if ! timeout 2 bash -c 'printf g > "$1"' _ "$fifo"; then
      echo "Could not release the controlled host workload." >&2
    fi
  fi
  if [[ -n "$child" ]]; then
    if ! wait "$child"; then echo "Controlled host workload failed." >&2; fi
  fi
  if [[ -n "$collector" ]]; then
    if ! wait "$collector"; then echo "Host agent failed." >&2; fi
  fi
  if (( owns_fifo )) && [[ -p "$fifo" && ! -L "$fifo" ]]; then rm -- "$fifo"; fi
}
trap finish EXIT

mkdir -p -- "$work/evidence"
for file in host-events.jsonl host-meta.json host-workload.log host-agent.err; do
  if [[ -e "$work/evidence/$file" || -L "$work/evidence/$file" ]]; then
    echo "Preserve or move existing host evidence first." >&2
    exit 1
  fi
done
if [[ -e "$fifo" || -L "$fifo" ]]; then echo "The host trigger path already exists." >&2; exit 1; fi
mkfifo -m 600 -- "$fifo"
owns_fifo=1
"$work/fixture" fifo "$fifo" > "$work/evidence/host-workload.log" &
child=$!
cgroup="$(cgroup_for_pid "$child")"
jq -n --argjson tgid "$child" --arg cgroup "$cgroup" '{tgid:$tgid,cgroup_id:$cgroup}' \
  > "$work/evidence/host-meta.json"
sudo "$work/agent" "$work/agent.bpf.o" "$child" "$cgroup" 8 \
  > "$work/evidence/host-events.jsonl" 2> "$work/evidence/host-agent.err" &
collector=$!
if ! wait_for_agent "$work/evidence/host-events.jsonl" "$collector"; then
  cat "$work/evidence/host-agent.err" >&2
  exit 1
fi
timeout 2 bash -c 'printf g > "$1"' _ "$fifo"
wait "$child"
child=""
if ! wait "$collector"; then
  collector=""
  cat "$work/evidence/host-agent.err" >&2
  exit 1
fi
collector=""
echo "Host event and scope recorded."
