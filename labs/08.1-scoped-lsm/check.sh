#!/usr/bin/env bash
set -uo pipefail
. "$(dirname -- "${BASH_SOURCE[0]}")/../../bin/lib.sh"

work="$LAB_HOME/8.1"
say "Lab 8.1: scoped BPF LSM enforcement"
check "fixture readable before policy" cmp -s "$work/protected.txt" "$work/evidence/before.txt"
check "another process could read during policy" cmp -s "$work/evidence/before.txt" "$work/evidence/unrelated.txt"
check "target open failed" grep -qx '1' "$work/evidence/blocked.status"
check "target received EPERM" grep -Fq 'Operation not permitted' "$work/evidence/blocked.err"
check "the policy counted a denial without read errors" grep -Eq '^STATS denied=[1-9][0-9]* read_errors=0$' "$work/evidence/policy.log"
check "fixture readable again after detach" cmp -s "$work/evidence/before.txt" "$work/evidence/after.txt"
finish
