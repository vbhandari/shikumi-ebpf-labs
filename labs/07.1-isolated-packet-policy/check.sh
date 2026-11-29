#!/usr/bin/env bash
set -uo pipefail
. "$(dirname -- "${BASH_SOURCE[0]}")/../../bin/lib.sh"

work="$LAB_HOME/7.1"
say "Lab 7.1: isolated packet policy"
for mode in xdp tcx; do
  check "$mode baseline ping succeeded" grep -q '1 received' "$work/evidence/$mode-before.log"
  check "$mode ping was dropped" grep -qx '1' "$work/evidence/$mode-during.status"
  check "$mode program counted a drop" grep -Eq "^DROPPED mode=$mode count=[1-9][0-9]*$" "$work/evidence/$mode-policy.log"
  check "$mode ping recovered after detach" grep -q '1 received' "$work/evidence/$mode-after.log"
done
finish
