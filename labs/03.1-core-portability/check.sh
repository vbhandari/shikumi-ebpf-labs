#!/usr/bin/env bash
set -uo pipefail
. "$(dirname -- "${BASH_SOURCE[0]}")/../../bin/lib.sh"

work="$LAB_HOME/3.1"
say "Lab 3.1: CO-RE portability"
check "local object matches its recorded hash" bash -c 'cd "$1" && sha256sum -c artifact.sha256' _ "$work"
check "local kernel recorded" test -s "$work/evidence/local/kernel.txt"
check "local controlled exec observed" grep -Eq '^EVENT tgid=[1-9][0-9]* comm=true$' "$work/evidence/local/exec.log"
check "second kernel recorded" test -s "$work/evidence/second/kernel.txt"
check "second controlled exec observed" grep -Eq '^EVENT tgid=[1-9][0-9]* comm=true$' "$work/evidence/second/exec.log"
if [[ -s "$work/evidence/local/kernel.txt" && -s "$work/evidence/second/kernel.txt" ]]; then
  if cmp -s "$work/evidence/local/kernel.txt" "$work/evidence/second/kernel.txt"; then
    bad "The portability test must use a different kernel release"
  else
    ok "Different kernel releases recorded"
  fi
fi
if [[ -s "$work/artifact.sha256" && -s "$work/evidence/second/artifact.sha256" ]]; then
  local_hash="$(awk 'NR == 1 {print $1}' "$work/artifact.sha256")"
  second_hash="$(cat "$work/evidence/second/artifact.sha256")"
  if [[ "$local_hash" =~ ^[[:xdigit:]]{64}$ && "$local_hash" == "$second_hash" ]]; then
    ok "The second kernel used the same BPF object"
  else
    bad "The BPF object hashes differ or are invalid"
  fi
else
  bad "Second-kernel object hash recorded"
fi
finish
