#!/usr/bin/env bash
set -euo pipefail

repo="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/shikumi-ebpf-vm.XXXXXXXX")"
export LAB_HOME="$tmp"
child=""

cleanup() {
  local file
  if [[ -n "$child" ]]; then
    if ! wait "$child"; then echo "Controlled smoke-test child failed." >&2; fi
  fi
  for file in \
    "$tmp/exec.log" "$tmp/3.1/Makefile" "$tmp/3.1/core-exec.c" "$tmp/3.1/core-exec.bpf.c" \
    "$tmp/3.1/event.h" "$tmp/3.1/core-exec" "$tmp/3.1/core-exec.bpf.o" \
    "$tmp/3.1/vmlinux.h" "$tmp/3.1/vmlinux.h.tmp"; do
    if [[ -f "$file" || -L "$file" ]]; then rm -- "$file"; fi
  done
  if [[ -d "$tmp/3.1" && ! -L "$tmp/3.1" ]]; then rmdir -- "$tmp/3.1"; fi
  rmdir -- "$tmp"
}
trap cleanup EXIT

if ! sudo -n true; then
  echo "Authenticate sudo first with 'sudo -v' on the dedicated VM." >&2
  exit 1
fi
bash "$repo/labs/03.1-core-portability/setup.sh"
cd "$tmp/3.1"
make
(sleep 5; exec /usr/bin/true) & child=$!
sudo -n ./core-exec core-exec.bpf.o "$child" 9 | tee "$tmp/exec.log"
wait "$child"
child=""
if ! grep -Eq '^EVENT tgid=[1-9][0-9]* comm=true$' "$tmp/exec.log"; then
  echo "The selected exec event was not observed." >&2
  exit 1
fi
echo "Privileged local-kernel smoke test passed; cross-kernel portability is not tested."
