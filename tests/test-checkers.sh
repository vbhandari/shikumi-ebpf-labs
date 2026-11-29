#!/usr/bin/env bash
set -euo pipefail

repo="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/shikumi-ebpf-checks.XXXXXXXX")"
export LAB_HOME="$tmp/labs"

cleanup() {
  local file dir
  for file in \
    "$tmp/check.log" \
    "$LAB_HOME/3.1/core-exec.bpf.o" "$LAB_HOME/3.1/artifact.sha256" \
    "$LAB_HOME/3.1/evidence/local/kernel.txt" "$LAB_HOME/3.1/evidence/local/exec.log" \
    "$LAB_HOME/3.1/evidence/second/kernel.txt" "$LAB_HOME/3.1/evidence/second/exec.log" "$LAB_HOME/3.1/evidence/second/artifact.sha256" \
    "$LAB_HOME/4.1/evidence/normal.log" "$LAB_HOME/4.1/evidence/burst.log" \
    "$LAB_HOME/10.1/evidence/before.log" "$LAB_HOME/10.1/evidence/pass.log" \
    "$LAB_HOME/10.1/evidence/drop.status" "$LAB_HOME/10.1/evidence/rollback.log" \
    "$LAB_HOME/10.1/evidence/link-pass.json" "$LAB_HOME/10.1/evidence/link-drop.json" "$LAB_HOME/10.1/evidence/link-rollback.json" \
    "$LAB_HOME/12.1/evidence/host-meta.json" "$LAB_HOME/12.1/evidence/host-events.jsonl" \
    "$LAB_HOME/12.1/evidence/container-meta.json" "$LAB_HOME/12.1/evidence/container-events.jsonl" \
    "$LAB_HOME/12.1/evidence/container-workload.log"; do
    if [[ -f "$file" || -L "$file" ]]; then rm -- "$file"; fi
  done
  for dir in \
    "$LAB_HOME/3.1/evidence/local" "$LAB_HOME/3.1/evidence/second" "$LAB_HOME/3.1/evidence" "$LAB_HOME/3.1" \
    "$LAB_HOME/4.1/evidence" "$LAB_HOME/4.1" \
    "$LAB_HOME/10.1/evidence" "$LAB_HOME/10.1" \
    "$LAB_HOME/12.1/evidence" "$LAB_HOME/12.1" "$LAB_HOME" "$tmp"; do
    if [[ -d "$dir" && ! -L "$dir" ]]; then rmdir -- "$dir"; fi
  done
}
trap cleanup EXIT

expect_failure() {
  local id="$1" reason="$2"
  if bash "$repo/bin/shikumi-check" lab "$id" > "$tmp/check.log" 2>&1; then
    echo "Lab $id unexpectedly accepted invalid evidence." >&2
    exit 1
  fi
  if ! grep -Fq "$reason" "$tmp/check.log"; then
    echo "Lab $id failed for the wrong reason:" >&2
    cat "$tmp/check.log" >&2
    exit 1
  fi
}

mkdir -p "$LAB_HOME/3.1/evidence/local" "$LAB_HOME/3.1/evidence/second" \
         "$LAB_HOME/4.1/evidence" "$LAB_HOME/10.1/evidence" "$LAB_HOME/12.1/evidence"
printf 'test object\n' > "$LAB_HOME/3.1/core-exec.bpf.o"
(cd "$LAB_HOME/3.1" && sha256sum core-exec.bpf.o > artifact.sha256)
printf 'kernel-a\n' > "$LAB_HOME/3.1/evidence/local/kernel.txt"
printf 'kernel-b\n' > "$LAB_HOME/3.1/evidence/second/kernel.txt"
printf 'EVENT tgid=42 comm=true\n' > "$LAB_HOME/3.1/evidence/local/exec.log"
printf 'EVENT tgid=43 comm=true\n' > "$LAB_HOME/3.1/evidence/second/exec.log"
awk '{print $1}' "$LAB_HOME/3.1/artifact.sha256" > "$LAB_HOME/3.1/evidence/second/artifact.sha256"
bash "$repo/bin/shikumi-check" lab 3.1 >/dev/null
printf 'kernel-a\n' > "$LAB_HOME/3.1/evidence/second/kernel.txt"
expect_failure 3.1 'The portability test must use a different kernel release'
printf 'kernel-b\n' > "$LAB_HOME/3.1/evidence/second/kernel.txt"
printf '%064d\n' 0 > "$LAB_HOME/3.1/evidence/second/artifact.sha256"
expect_failure 3.1 'The BPF object hashes differ or are invalid'

printf 'SUMMARY attempted=100 delivered=100 lost=0\n' > "$LAB_HOME/4.1/evidence/normal.log"
printf 'SUMMARY attempted=8000 delivered=255 lost=7745\n' > "$LAB_HOME/4.1/evidence/burst.log"
bash "$repo/bin/shikumi-check" lab 4.1 >/dev/null
printf 'SUMMARY attempted=8000 delivered=8000 lost=0\n' > "$LAB_HOME/4.1/evidence/burst.log"
expect_failure 4.1 'burst workload accounted for with visible loss'

for file in before pass rollback; do
  printf '1 packets transmitted, 1 received\n' > "$LAB_HOME/10.1/evidence/$file.log"
done
printf '1\n' > "$LAB_HOME/10.1/evidence/drop.status"
printf '{"id":7,"prog_id":11}\n' > "$LAB_HOME/10.1/evidence/link-pass.json"
printf '{"id":7,"prog_id":12}\n' > "$LAB_HOME/10.1/evidence/link-drop.json"
printf '{"id":7,"prog_id":13}\n' > "$LAB_HOME/10.1/evidence/link-rollback.json"
bash "$repo/bin/shikumi-check" lab 10.1 >/dev/null
printf '{"id":8,"prog_id":12}\n' > "$LAB_HOME/10.1/evidence/link-drop.json"
expect_failure 10.1 'same pinned link changed programs for upgrade and rollback'

printf '{"tgid":42,"cgroup_id":"123"}\n' > "$LAB_HOME/12.1/evidence/host-meta.json"
printf '{"tgid":43,"cgroup_id":"456"}\n' > "$LAB_HOME/12.1/evidence/container-meta.json"
printf '%s\n' \
  '{"type":"ready","target":42,"cgroup_id":"123"}' \
  '{"type":"exec","tgid":42,"cgroup_id":"123","comm":"fixture"}' \
  '{"type":"summary","attempted":1,"delivered":1,"lost":0}' > "$LAB_HOME/12.1/evidence/host-events.jsonl"
printf '%s\n' \
  '{"type":"ready","target":43,"cgroup_id":"456"}' \
  '{"type":"exec","tgid":43,"cgroup_id":"456","comm":"fixture"}' \
  '{"type":"summary","attempted":1,"delivered":1,"lost":0}' > "$LAB_HOME/12.1/evidence/container-events.jsonl"
printf 'WORKLOAD phase=observed pid=1\n' > "$LAB_HOME/12.1/evidence/container-workload.log"
bash "$repo/bin/shikumi-check" lab 12.1 >/dev/null
printf '%s\n' \
  '{"type":"ready","target":43,"cgroup_id":"456"}' \
  '{"type":"exec","tgid":43,"cgroup_id":"999","comm":"fixture"}' \
  '{"type":"summary","attempted":1,"delivered":1,"lost":0}' > "$LAB_HOME/12.1/evidence/container-events.jsonl"
expect_failure 12.1 'container exec matched its recorded PID and cgroup without loss'

echo "Evidence checker tests passed."
