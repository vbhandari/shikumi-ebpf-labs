# Lab 6.1: Measure latency with a histogram

**Module M06 - about 75 minutes - [Lab index](../../README.md#lab-index)**

**Goal:** Pair syscall entry and exit by thread and interpret a bounded
latency histogram without mistaking it for an application-wide percentile.

## Before you start

Complete [Lab 4.1](../04.1-maps-and-events/README.md), whose controlled
multithreaded workload is reused here, and
[Lab 5.1](../05.1-tracing-attribution/README.md). The target VM needs the
`getpid` entry and exit tracepoints.

## Steps

1. Prepare the script and build the existing workload if necessary:

   ```bash
   bash ~/shikumi-ebpf-labs/labs/06.1-latency-histograms/setup.sh
   cd "${LAB_HOME:-$HOME/labs}/6.1"
   mkdir -p evidence
   make -C "${LAB_HOME:-$HOME/labs}/4.1" workload
   sudo -v
   ```

   The workload sources live in Lab 4.1's work directory
   (`${LAB_HOME:-$HOME/labs}/4.1`); if you removed that directory after Lab
   4.1, rerun its setup and build first or the `make` above fails.

2. Start four threads making 100 calls each, after a five-second pause:

   ```bash
   "${LAB_HOME:-$HOME/labs}/4.1/workload" 4 100 1000 5 > evidence/workload.log & target=$!
   set -o pipefail
   sudo bpftrace -B line -q latency.bt "$target" 2> evidence/histogram.err | tee evidence/histogram.log
   wait "$target"
   bash ~/shikumi-ebpf-labs/bin/shikumi-check lab 6.1
   ```

   The tracer announces readiness and prints after 12 seconds. Inspect
   `evidence/histogram.err` on failure. If startup is unusually slow, increase
   the workload's start delay and the script's end interval.

3. Interpret the logarithmic microsecond buckets. The clock interval covers
   kernel tracepoint entry to exit, including the cost and scheduling effects
   of observation. It is not the time for the whole application request.

## Checks

Exactly 400 paired calls and a histogram are printed. A missing entry or exit
would reduce the sample count; do not infer missing-event loss from the
histogram alone.

## Stretch challenge

Repeat with different thread counts and pacing. Compare traced and untraced
workload duration in Lab 11. Explain the histogram's bucket precision and why
an exact p99 cannot be recovered from broad buckets.

## Cleanup

```bash
bash ~/shikumi-ebpf-labs/labs/06.1-latency-histograms/cleanup.sh
```

Stop only this tracer in its own terminal if interrupted. Evidence is kept.

## Tested

Ubuntu 26.04.1 x86-64, kernel `7.0.0-42-generic` and bpftrace 0.25.0.
The four-thread workload produced 400 paired samples and a histogram; the
checks and repeat cleanup passed.
