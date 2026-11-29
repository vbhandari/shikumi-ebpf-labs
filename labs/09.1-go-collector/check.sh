#!/usr/bin/env bash
set -uo pipefail
. "$(dirname -- "${BASH_SOURCE[0]}")/../../bin/lib.sh"

work="$LAB_HOME/9.1"
say "Lab 9.1: Go collector"
check "Go collector observed its selected process without userspace drops" \
  jq -s -e '
    (map(select(.type == "ready")) | first | .target) as $target |
    ($target | type == "number" and . > 0) and
    any(.[]; .type == "exec" and .tgid == $target and .comm == "true") and
    any(.[]; .type == "summary" and .processed == 1 and .dropped_user == 0)
  ' "$work/evidence/events.jsonl"
finish
