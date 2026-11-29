#!/usr/bin/env bash
set -euo pipefail
. "$(dirname -- "${BASH_SOURCE[0]}")/../../bin/lib.sh"

work="$LAB_HOME/11.1"
verifier="$LAB_HOME/2.1"
core="$LAB_HOME/3.1"
metrics="$LAB_HOME/4.1"
child=""

finish() {
  if [[ -n "$child" ]]; then
    if ! wait "$child"; then echo "Benchmark child failed." >&2; fi
  fi
}
trap finish EXIT

for file in "$work/bench" "$verifier/load-bpf" "$verifier/invalid.bpf.o" \
            "$core/core-exec" "$metrics/metrics" "$metrics/metrics.bpf.o"; do
  if [[ ! -f "$file" ]]; then
    echo "Missing prerequisite $file; build the earlier lab first." >&2
    exit 1
  fi
done
if [[ -e "$work/missing-object.bpf.o" ]]; then
  echo "The intended missing-object path already exists; refusing the fault test." >&2
  exit 1
fi
if ! mkdir -- "$work/evidence"; then
  echo "Evidence already exists; preserve or move it before another run." >&2
  exit 1
fi

if sudo "$verifier/load-bpf" "$verifier/invalid.bpf.o" > "$work/evidence/verifier.log" 2>&1; then
  echo "The invalid program unexpectedly loaded." >&2
  exit 1
fi
if ! grep -Eq "invalid mem access.*scalar" "$work/evidence/verifier.log"; then
  echo "The failure was not the expected verifier rejection." >&2
  cat "$work/evidence/verifier.log" >&2
  exit 1
fi
if sudo "$core/core-exec" "$work/missing-object.bpf.o" "$$" 1 > "$work/evidence/missing-object.log" 2>&1; then
  echo "The missing object unexpectedly loaded." >&2
  exit 1
fi
if ! grep -Fq 'Cannot open BPF object' "$work/evidence/missing-object.log"; then
  echo "The missing-object failure was not diagnosed." >&2
  cat "$work/evidence/missing-object.log" >&2
  exit 1
fi

for run in 1 2 3; do
  "$work/bench" 100000 0 > "$work/evidence/baseline-$run.log"
  "$work/bench" 100000 3 > "$work/evidence/traced-$run.log" &
  child=$!
  sudo "$metrics/metrics" "$metrics/metrics.bpf.o" "$child" 9 0 \
    > "$work/evidence/metrics-$run.log" 2> "$work/evidence/metrics-$run.err"
  wait "$child"
  child=""
done

awk '
  FNR == 1 {
    split($2, calls, "="); split($3, elapsed, "=")
    if ($1 != "BENCH" || calls[2] != 100000 || elapsed[2] !~ /^[0-9]+$/ || elapsed[2] <= 0)
      exit 1
    if (FILENAME ~ /baseline-/) { baseline += elapsed[2]; baselines++ }
    else { traced += elapsed[2]; traces++ }
  }
  END {
    if (baselines != 3 || traces != 3 || baseline <= 0) exit 1
    printf "MEAN baseline_ns=%.0f traced_ns=%.0f ratio=%.3f\n",
           baseline / 3, traced / 3, traced / baseline
  }
' "$work"/evidence/baseline-{1,2,3}.log "$work"/evidence/traced-{1,2,3}.log \
  | tee "$work/evidence/comparison.txt"
