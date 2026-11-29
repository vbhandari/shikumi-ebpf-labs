#!/usr/bin/env bash
set -uo pipefail
# shellcheck source=bin/lib.sh
. "$(dirname -- "${BASH_SOURCE[0]}")/../../bin/lib.sh"

report="$LAB_HOME/0.1/vm-report.txt"
say "Lab 0.1: VM report"
if [[ ! -s "$report" ]]; then
  bad "Missing report: $report"
  finish
  exit 1
fi

if [[ -r /etc/os-release ]]; then
  # shellcheck source=/dev/null
  . /etc/os-release
  check "running Ubuntu" test "${ID:-}" = ubuntu
  check "running Ubuntu 26.04" test "${VERSION_ID:-}" = 26.04
else
  bad "Cannot read /etc/os-release"
fi
check "running x86-64" test "$(uname -m)" = x86_64
check "Ubuntu recorded" grep -Fx 'os_id=ubuntu' "$report"
check "Ubuntu 26.04 recorded" grep -Fx 'os_version=26.04' "$report"
check "x86-64 recorded" grep -Fx 'architecture=x86_64' "$report"
check "running kernel recorded" grep -Fx "kernel=$(uname -r)" "$report"
check "BTF recorded" grep -Fx 'btf=present' "$report"
check "kernel BTF is readable" test -r /sys/kernel/btf/vmlinux
finish
