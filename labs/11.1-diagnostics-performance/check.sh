#!/usr/bin/env bash
set -uo pipefail
. "$(dirname -- "${BASH_SOURCE[0]}")/../../bin/lib.sh"

benchmark_valid() {
  awk '
    $1 == "BENCH" && NF == 3 {
      split($2, c, "="); split($3, t, "=")
      if (c[1] == "calls" && c[2] == 100000 &&
          t[1] == "elapsed_ns" && t[2] ~ /^[0-9]+$/ && t[2] > 0) found = 1
    }
    END { exit !found }
  ' "$1"
}

accounting_valid() {
  awk '
    $1 == "SUMMARY" && NF == 4 {
      split($2, a, "="); split($3, d, "="); split($4, l, "=")
      if (a[1] == "attempted" && d[1] == "delivered" && l[1] == "lost" &&
          a[2] ~ /^[0-9]+$/ && d[2] ~ /^[0-9]+$/ && l[2] ~ /^[0-9]+$/ &&
          a[2] == 100000 && a[2] == d[2] + l[2]) found = 1
    }
    END { exit !found }
  ' "$1"
}

work="$LAB_HOME/11.1"
say "Lab 11.1: diagnostics and performance"
check "verifier fault produced the expected diagnosis" grep -Eq "invalid mem access.*scalar" "$work/evidence/verifier.log"
check "missing object produced an explicit error" grep -Fq 'Cannot open BPF object' "$work/evidence/missing-object.log"
for run in 1 2 3; do
  check "baseline $run measured 100000 calls" benchmark_valid "$work/evidence/baseline-$run.log"
  check "traced run $run measured 100000 calls" benchmark_valid "$work/evidence/traced-$run.log"
  check "traced run $run accounted for its events" accounting_valid "$work/evidence/metrics-$run.log"
done
check "benchmark comparison recorded" grep -Eq '^MEAN baseline_ns=[1-9][0-9]* traced_ns=[1-9][0-9]* ratio=[0-9]+[.][0-9]+$' "$work/evidence/comparison.txt"
finish
