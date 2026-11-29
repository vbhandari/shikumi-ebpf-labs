#!/usr/bin/env bash
set -uo pipefail
. "$(dirname -- "${BASH_SOURCE[0]}")/../../bin/lib.sh"

summary_matches() {
  local file="$1" expected="$2" mode="$3"
  awk -v expected="$expected" -v mode="$mode" '
    $1 == "SUMMARY" && NF == 4 {
      split($2, a, "="); split($3, d, "="); split($4, l, "=")
      if (a[1] == "attempted" && d[1] == "delivered" && l[1] == "lost" &&
          a[2] ~ /^[0-9]+$/ && d[2] ~ /^[0-9]+$/ && l[2] ~ /^[0-9]+$/ &&
          a[2] == expected && a[2] == d[2] + l[2] && d[2] > 0 &&
          ((mode == "normal" && l[2] == 0) || (mode == "burst" && l[2] > 0)))
        found = 1
    }
    END { exit !found }
  ' "$file"
}

work="$LAB_HOME/4.1"
say "Lab 4.1: maps and event transport"
check "paced workload accounted for without loss" summary_matches "$work/evidence/normal.log" 100 normal
check "burst workload accounted for with visible loss" summary_matches "$work/evidence/burst.log" 8000 burst
finish
