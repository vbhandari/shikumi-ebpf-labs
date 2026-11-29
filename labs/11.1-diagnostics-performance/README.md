# Lab 11.1: Diagnose failures and measure observer cost

**Module M11 - about 2 hours - [Lab index](../../README.md#lab-index)**

**Goal:** Distinguish a verifier rejection from a missing-object error and
measure a scoped tracing experiment without hiding event loss.

## Before you start

Complete and build the local exercises in
[Lab 2.1](../02.1-verifier-repair/README.md),
[Lab 3.1](../03.1-core-portability/README.md), and
[Lab 4.1](../04.1-maps-and-events/README.md). A second kernel is not needed
for this experiment. Use the same VM and avoid interpreting results while
other workloads compete heavily for CPU.

## Steps

1. Prepare and examine the benchmark and runner:

   ```bash
   bash ~/shikumi-ebpf-labs/labs/11.1-diagnostics-performance/setup.sh
   cd "${LAB_HOME:-$HOME/labs}/11.1"
   make
   sudo -v
   ```

2. Run two controlled failures and three baseline/traced pairs:

   ```bash
   bash ~/shikumi-ebpf-labs/labs/11.1-diagnostics-performance/run.sh
   bash ~/shikumi-ebpf-labs/bin/shikumi-check lab 11.1
   cat evidence/comparison.txt
   ```

   The runner refuses to overwrite an existing `evidence/` directory. Preserve
   or move it before a repeat. Each benchmark measures 100,000 actual
   `getpid` syscalls using a monotonic clock. For traced runs, Lab 4.1's
   collector records attempted, delivered, and lost events for the one
   benchmark process. Each trace starts after a three-second delay and runs
   for nine seconds; adjust both in the runner if the VM cannot attach in
   time.

3. Inspect the error logs and the three measurements. `ratio` is the traced
   mean divided by the untraced mean for this narrow experiment. Compare it
   with the per-run values and event losses.

## Checks

The verifier log identifies the invalid scalar access, the missing object
produces an explicit error, and all six timings are positive. Each traced run
accounts for exactly 100,000 hook events as `delivered + lost`.

## Stretch challenge

Alternate the order of baseline and traced runs, repeat on an idle VM, and
compare variability. Explain warm-up, scheduling, CPU frequency, measurement
resolution, ring-buffer pressure, and why this microbenchmark is not an
application-wide overhead or latency guarantee.

## Cleanup

```bash
bash ~/shikumi-ebpf-labs/labs/11.1-diagnostics-performance/cleanup.sh
```

The scoped collectors detach on exit. Evidence remains for comparison.

## Tested

Ubuntu 26.04.1 x86-64, kernel `7.0.0-42-generic`, clang 21.1.8 and libbpf
1.6.3. Both fault diagnoses and all six runs passed. One run measured an
11.734 traced/untraced mean ratio for this syscall-heavy microbenchmark;
that number is not a general application overhead.
