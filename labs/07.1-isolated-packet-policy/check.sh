#!/usr/bin/env bash
set -uo pipefail
. "$(dirname -- "${BASH_SOURCE[0]}")/../../bin/lib.sh"

work="$LAB_HOME/7.1"
say "Lab 7.1: isolated packet policy"
check "TCX support statement is readable" test -r "$work/support.txt"
if [[ -r "$work/support.txt" ]]; then
  if grep -q 'TODO' "$work/support.txt"; then
    bad "Complete the TCX support statement"
  elif [[ $? -eq 1 ]]; then
    ok "TCX support statement has no placeholders"
  else
    bad "Could not inspect TCX support statement"
  fi
  check "TCX has a status and any required reason" \
    grep -Eq '^tcx=(supported|unsupported: .+)$' "$work/support.txt"
fi
modes=(xdp)
if grep -Eq '^tcx=supported$' "$work/support.txt" 2>/dev/null; then
  modes+=(tcx)
fi
for mode in "${modes[@]}"; do
  check "$mode baseline ping succeeded" grep -q '1 received' "$work/evidence/$mode-before.log"
  check "$mode ping was dropped" grep -qx '1' "$work/evidence/$mode-during.status"
  check "$mode program counted a drop" grep -Eq "^DROPPED mode=$mode count=[1-9][0-9]*$" "$work/evidence/$mode-policy.log"
  check "$mode ping recovered after detach" grep -q '1 received' "$work/evidence/$mode-after.log"
done
finish
