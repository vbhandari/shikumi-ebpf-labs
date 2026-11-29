#!/usr/bin/env bash
set -euo pipefail

repo="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/shikumi-ebpf-test.XXXXXXXX")"
cleanup() {
  if [[ -f "$tmp/0.1/vm-report.example.txt" ]]; then
    rm -- "$tmp/0.1/vm-report.example.txt"
  fi
  if [[ -d "$tmp/0.1" ]]; then
    rmdir -- "$tmp/0.1"
  fi
  rmdir -- "$tmp"
}
trap cleanup EXIT
export LAB_HOME="$tmp"
# shellcheck source=bin/lib.sh
. "$repo/bin/lib.sh"

[[ "$(lab_dir 0.1)" == "$repo/labs/00.1-provision-and-verify" ]]
if lab_dir '../0.1' >/dev/null 2>&1; then
  echo "Invalid lab ID was accepted." >&2
  exit 1
fi
if lab_dir 99.1 >/dev/null 2>&1; then
  echo "A missing lab was accepted." >&2
  exit 1
fi

bash "$repo/labs/00.1-provision-and-verify/setup.sh" >/dev/null
printf 'learner work\n' > "$tmp/0.1/vm-report.example.txt"
bash "$repo/labs/00.1-provision-and-verify/setup.sh" >/dev/null
if [[ "$(cat "$tmp/0.1/vm-report.example.txt")" != "learner work" ]]; then
  echo "Repeated setup overwrote learner work." >&2
  exit 1
fi

echo "Foundation helper tests passed."
