#!/usr/bin/env bash
set -uo pipefail
. "$(dirname -- "${BASH_SOURCE[0]}")/../../bin/lib.sh"

work="$LAB_HOME/6.1"
say "Lab 6.1: latency histogram"
check "400 controlled calls measured" grep -qx '@samples: 400' "$work/evidence/histogram.log"
check "latency histogram printed" grep -qx '@latency_us:' "$work/evidence/histogram.log"
finish
