#!/usr/bin/env bash
set -uo pipefail
. "$(dirname -- "${BASH_SOURCE[0]}")/../../bin/lib.sh"

work="$LAB_HOME/2.1"
say "Lab 2.1: verifier repair"
check "invalid program reached the verifier" grep -Eq "invalid mem access.*scalar" "$work/evidence/invalid.log"
check "invalid program failed to load" grep -q '^LOAD_ERROR=' "$work/evidence/invalid.log"
check "repaired program loaded" grep -qx 'LOAD_OK' "$work/evidence/fixed.log"
finish
