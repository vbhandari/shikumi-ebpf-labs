#!/usr/bin/env bash
set -euo pipefail

repo="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/shikumi-ebpf-builds.XXXXXXXX")"
export LAB_HOME="$tmp"

cleanup() {
  local file dir
  for file in \
    "$tmp/2.1/Makefile" "$tmp/2.1/load-bpf.c" "$tmp/2.1/invalid.bpf.c" "$tmp/2.1/fixed.bpf.c" "$tmp/2.1/load-bpf" "$tmp/2.1/invalid.bpf.o" "$tmp/2.1/fixed.bpf.o" \
    "$tmp/3.1/Makefile" "$tmp/3.1/core-exec.c" "$tmp/3.1/core-exec.bpf.c" "$tmp/3.1/event.h" "$tmp/3.1/core-exec" \
    "$tmp/4.1/Makefile" "$tmp/4.1/workload.c" "$tmp/4.1/metrics.c" "$tmp/4.1/metrics.bpf.c" "$tmp/4.1/event.h" "$tmp/4.1/workload" "$tmp/4.1/metrics" "$tmp/4.1/metrics.bpf.o" \
    "$tmp/5.1/Makefile" "$tmp/5.1/connect-attempt.c" "$tmp/5.1/connect.bt" "$tmp/5.1/connect-attempt" \
    "$tmp/7.1/Makefile" "$tmp/7.1/policy.c" "$tmp/7.1/policy.bpf.c" "$tmp/7.1/policy" "$tmp/7.1/policy.bpf.o" "$tmp/7.1/support.txt" \
    "$tmp/8.1/Makefile" "$tmp/8.1/guard.c" "$tmp/8.1/guard.bpf.c" "$tmp/8.1/policy.h" "$tmp/8.1/protected.txt" "$tmp/8.1/guard" \
    "$tmp/10.1/Makefile" "$tmp/10.1/manager.c" "$tmp/10.1/versions.bpf.c" "$tmp/10.1/manager" "$tmp/10.1/versions.bpf.o" \
    "$tmp/11.1/Makefile" "$tmp/11.1/bench.c" "$tmp/11.1/bench" \
    "$tmp/12.1/Makefile" "$tmp/12.1/agent.c" "$tmp/12.1/agent.bpf.c" "$tmp/12.1/event.h" "$tmp/12.1/fixture.c" "$tmp/12.1/agent" "$tmp/12.1/agent.bpf.o" "$tmp/12.1/fixture"; do
    if [[ -f "$file" || -L "$file" ]]; then rm -- "$file"; fi
  done
  for dir in "$tmp/2.1" "$tmp/3.1" "$tmp/4.1" "$tmp/5.1" "$tmp/7.1" "$tmp/8.1" "$tmp/10.1" "$tmp/11.1" "$tmp/12.1" "$tmp"; do
    if [[ -d "$dir" && ! -L "$dir" ]]; then rmdir -- "$dir"; fi
  done
}
trap cleanup EXIT

find "$repo/bin" "$repo/labs" "$repo/vm" "$repo/tests" -type f \
  \( -name '*.sh' -o -name shikumi-check \) -print0 | xargs -0 -n1 bash -n
bash "$repo/tests/test-foundation.sh"
bash "$repo/tests/test-checkers.sh"

for lab in \
  02.1-verifier-repair 03.1-core-portability 04.1-maps-and-events \
  05.1-tracing-attribution 07.1-isolated-packet-policy 08.1-scoped-lsm \
  10.1-link-lifecycle 11.1-diagnostics-performance 12.1-container-aware-agent; do
  bash "$repo/labs/$lab/setup.sh" >/dev/null
done
for id in 2.1 4.1 5.1 7.1 10.1 11.1 12.1; do
  make -C "$tmp/$id"
done
make -C "$tmp/3.1" core-exec
make -C "$tmp/8.1" guard
(cd "$repo/labs/09.1-go-collector/files" && go test -mod=readonly ./...)
echo "Unprivileged syntax, checker, build, and Go tests passed."
