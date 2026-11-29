# Lab 4.1: Account for concurrent events and loss

**Module M04 - about 90 minutes - [Lab index](../../README.md#lab-index)**

**Goal:** Compare a per-CPU map with ring-buffer delivery under a paced load
and a deliberately overloaded consumer.

## Before you start

Complete [Lab 3.1](../03.1-core-portability/README.md) through its first-VM
exercise. A second kernel is not needed here. The `getpid` syscall tracepoint,
per-CPU array and ring-buffer maps must be supported. The BPF program filters
for one process and counts calls from all of its threads.

## Steps

1. Prepare and examine `metrics.bpf.c`, `metrics.c`, and `workload.c`:

   ```bash
   bash ~/shikumi-ebpf-labs/labs/04.1-maps-and-events/setup.sh
   cd "${LAB_HOME:-$HOME/labs}/4.1"
   mkdir -p evidence
   make
   sudo -v
   ```

   The program increments an attempted counter before reserving space. If
   reservation fails it increments a separate loss counter. Userspace sums
   every possible CPU's value. The ring is deliberately only one 4 KiB page.

2. Run two paced threads. The child waits five seconds so the collector can
   attach. The collector runs for eight seconds and does not pause:

   ```bash
   ./workload 2 50 10000 5 > evidence/normal-workload.log & target=$!
   set -o pipefail
   sudo ./metrics metrics.bpf.o "$target" 8 0 | tee evidence/normal.log
   wait "$target"
   ```

   Expect 100 attempts, 100 deliveries, and zero losses. If `READY` did not
   appear before the workload began, repeat with a longer start delay and
   collector duration.

3. Generate 8,000 calls while the collector intentionally pauses for seven
   seconds. This is a controlled loss experiment, not an ordinary operating
   configuration:

   ```bash
   ./workload 4 2000 0 5 > evidence/burst-workload.log & target=$!
   sudo ./metrics metrics.bpf.o "$target" 10 7000 | tee evidence/burst.log
   wait "$target"
   bash ~/shikumi-ebpf-labs/bin/shikumi-check lab 4.1
   ```

   The collector detaches, drains remaining events, sums the per-CPU counters,
   and reports `attempted = delivered + lost`. Loss must be positive in this
   burst. If attachment is unusually slow, increase the child's start delay,
   the pause, and the total duration together so the burst occurs during the
   pause.

## Checks

The paced run accounts for exactly 100 calls without loss; the burst accounts
for exactly 8,000 calls and reports nonzero loss. These are counts at this
hook, not a guarantee of application-level completeness. Per-CPU aggregation
and the ring buffer have different concurrency and ordering properties.

## Stretch challenge

Explain why incrementing a shared non-atomic counter can lose updates. Change
the event rate or buffer size and measure the loss. Restore the starter
settings before running the checker.

## Cleanup

```bash
bash ~/shikumi-ebpf-labs/labs/04.1-maps-and-events/cleanup.sh
```

No map is pinned. Stop a running collector in its own terminal if interrupted;
do not terminate unrelated processes.

## Tested

Ubuntu 26.04.1 x86-64, kernel `7.0.0-42-generic`, clang 21.1.8 and libbpf
1.6.3. The paced run reported `100 = 100 + 0`; the paused-consumer run
reported `8000 = 255 + 7745`. Exact burst delivery can vary by machine.
