#!/usr/bin/env bash
set -uo pipefail
. "$(dirname -- "${BASH_SOURCE[0]}")/../../bin/lib.sh"

work="$LAB_HOME/12.1"
say "Lab 12.1: container-aware agent"
for scope in host container; do
  check "$scope exec matched its recorded PID and cgroup without loss" \
    jq -s -e --slurpfile meta "$work/evidence/$scope-meta.json" '
      $meta[0] as $expected |
      any(.[]; .type == "ready" and .target == $expected.tgid and .cgroup_id == $expected.cgroup_id) and
      any(.[]; .type == "exec" and .tgid == $expected.tgid and .cgroup_id == $expected.cgroup_id and .comm == "fixture") and
      any(.[]; .type == "summary" and .attempted == 1 and .delivered == 1 and .lost == 0)
    ' "$work/evidence/$scope-events.jsonl"
done
check "fixture observed PID 1 inside the container" grep -qx 'WORKLOAD phase=observed pid=1' "$work/evidence/container-workload.log"
check "container host PID differs from its namespace PID" jq -e '.tgid > 1' "$work/evidence/container-meta.json"
finish
