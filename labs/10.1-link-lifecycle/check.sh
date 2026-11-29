#!/usr/bin/env bash
set -uo pipefail
. "$(dirname -- "${BASH_SOURCE[0]}")/../../bin/lib.sh"

work="$LAB_HOME/10.1"
say "Lab 10.1: link lifecycle"
check "baseline ping succeeded" grep -q '1 received' "$work/evidence/before.log"
check "pinned pass policy allowed ping" grep -q '1 received' "$work/evidence/pass.log"
check "upgraded policy dropped ping" grep -qx '1' "$work/evidence/drop.status"
check "rollback restored ping" grep -q '1 received' "$work/evidence/rollback.log"
check "same pinned link changed programs for upgrade and rollback" \
  jq -s -e '
    length == 3 and
    (.[0].id | type == "number") and
    .[0].id == .[1].id and .[1].id == .[2].id and
    (.[0].prog_id | type == "number") and
    .[0].prog_id != .[1].prog_id and .[1].prog_id != .[2].prog_id
  ' "$work/evidence/link-pass.json" "$work/evidence/link-drop.json" "$work/evidence/link-rollback.json"
finish
