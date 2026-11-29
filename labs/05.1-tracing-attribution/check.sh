#!/usr/bin/env bash
set -uo pipefail
. "$(dirname -- "${BASH_SOURCE[0]}")/../../bin/lib.sh"

paired_events() {
  awk '
    $1 == "CONNECT_ENTER" {
      split($2, p, "="); split($3, t, "=")
      if (p[1] == "tgid" && t[1] == "tid" && p[2] ~ /^[1-9][0-9]*$/ && t[2] ~ /^[1-9][0-9]*$/)
        entered[p[2] ":" t[2]] = 1
    }
    $1 == "CONNECT_EXIT" {
      split($2, p, "="); split($3, t, "="); split($4, r, "="); split($5, d, "=")
      if (p[1] == "tgid" && t[1] == "tid" && r[1] == "ret" && r[2] == -111 &&
          d[1] == "elapsed_us" && d[2] ~ /^[0-9]+$/ && entered[p[2] ":" t[2]])
        found = 1
    }
    END { exit !found }
  ' "$1"
}

work="$LAB_HOME/5.1"
say "Lab 5.1: tracing and attribution"
check "connection attempt and return correlated by thread" paired_events "$work/evidence/trace.log"
check "controlled workload observed connection refusal" grep -qx 'WORKLOAD_CONNECT ret=-1 errno=111' "$work/evidence/workload.log"
finish
