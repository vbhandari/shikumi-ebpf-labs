#!/usr/bin/env bash
set -euo pipefail
. "$(dirname -- "${BASH_SOURCE[0]}")/../../bin/lib.sh"

work="$LAB_HOME/8.1"
guard_pid=""
child_pid=""
export LC_ALL=C

finish() {
  if [[ -n "$guard_pid" ]]; then
    if ! wait "$guard_pid"; then echo "Guard loader failed." >&2; fi
  fi
  if [[ -n "$child_pid" ]]; then
    if ! wait "$child_pid"; then echo "Controlled child exited nonzero." >&2; fi
  fi
}
trap finish EXIT

if [[ ! -f "$work/protected.txt" || -L "$work/protected.txt" ]]; then
  echo "The lab fixture must be a regular, non-symlink file." >&2
  exit 1
fi
if ! sudo grep -Eq '(^|,)bpf(,|$)' /sys/kernel/security/lsm; then
  echo "BPF LSM is not active or the LSM list cannot be read; enforcement is unverified." >&2
  exit 1
fi
mkdir -p -- "$work/evidence"
cat "$work/protected.txt" > "$work/evidence/before.txt"
(sleep 5; exec cat "$work/protected.txt") > "$work/evidence/blocked.out" 2> "$work/evidence/blocked.err" &
child_pid=$!
sudo "$work/guard" "$work/guard.bpf.o" "$child_pid" "$work/protected.txt" 10 \
  > "$work/evidence/policy.log" 2> "$work/evidence/policy.err" &
guard_pid=$!
ready=0
for ((i = 0; i < 50; i++)); do
  if grep -Eq "^READY target=$child_pid inode=[1-9][0-9]*$" "$work/evidence/policy.log"; then
    ready=1
    break
  fi
  if ! kill -0 "$guard_pid" 2>/dev/null; then break; fi
  sleep 0.1
done
if (( ! ready )); then
  echo "BPF LSM did not attach before the workload; inspect policy.err." >&2
  cat "$work/evidence/policy.err" >&2
  exit 1
fi
cat "$work/protected.txt" > "$work/evidence/unrelated.txt"
if wait "$child_pid"; then
  status=0
else
  status=$?
fi
child_pid=""
printf '%s\n' "$status" > "$work/evidence/blocked.status"
if ! wait "$guard_pid"; then
  guard_pid=""
  cat "$work/evidence/policy.err" >&2
  exit 1
fi
guard_pid=""
cat "$work/evidence/policy.log"
cat "$work/protected.txt" > "$work/evidence/after.txt"
if [[ "$status" != 1 ]] || ! grep -Fq 'Operation not permitted' "$work/evidence/blocked.err"; then
  echo "The controlled child did not receive the expected EPERM denial." >&2
  exit 1
fi
echo "The target was denied; a separate reader and the post-detach read succeeded."
