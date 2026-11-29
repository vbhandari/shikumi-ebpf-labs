#!/usr/bin/env bash
set -uo pipefail
. "$(dirname -- "${BASH_SOURCE[0]}")/../../bin/lib.sh"

work="$LAB_HOME/13.1"
say "Lab 13.1: feature-gated fentry tracing"
check "BTF exposes the selected fentry target" grep -Fx 'fentry:vmlinux:__do_sys_getpid' "$work/evidence/feature.txt"
check "fentry observed 100 controlled calls" grep -qx '@fentry_calls: 100' "$work/evidence/fentry.log"
finish
