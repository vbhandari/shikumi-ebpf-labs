#!/usr/bin/env bash
set -uo pipefail
# shellcheck source=bin/lib.sh
. "$(dirname -- "${BASH_SOURCE[0]}")/../../bin/lib.sh"

work="$LAB_HOME/1.1"
evidence="$work/evidence"
say "Lab 1.1: capability inventory"

for file in kernel.txt os-release.txt clang.txt bpftool.txt bpftrace.txt libbpf.txt features.txt; do
  check "evidence recorded: $file" test -s "$evidence/$file"
done
check "feature probe succeeded" grep -Fx 0 "$evidence/features.status"
check "before inventory is a JSON array" jq -e 'type == "array"' "$evidence/programs-before.json"
check "after inventory is a JSON array" jq -e 'type == "array"' "$evidence/programs-after.json"
check "controlled exec observed" grep -Eq '^@execs\[true\]:[[:space:]]*[1-9]' "$evidence/exec.txt"
check "support statement is readable" test -r "$work/support.txt"
if [[ -r "$work/support.txt" ]]; then
  if grep -q 'TODO' "$work/support.txt"; then
    bad "Complete the support statement"
  elif [[ $? -eq 1 ]]; then
    ok "Support statement has no placeholders"
  else
    bad "Could not inspect support statement"
  fi
  check "tracing supported by the observed event" grep -Fx 'tracing=supported' "$work/support.txt"
  for key in xdp tcx bpf_lsm fentry; do
    check "$key has a status and any required reason" \
      grep -Eq "^${key}=(supported|unsupported: .+|unverified: .+)$" "$work/support.txt"
  done
  check "observation scope recorded" grep -Eq '^scope=.+' "$work/support.txt"
fi
finish
