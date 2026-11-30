# Lab 13.1: Feature-gated fentry tracing

**Advanced module - about 60 minutes - [Lab index](../../README.md#lab-index)**

**Goal:** Probe and exercise a BTF-described kernel function using fentry,
then distinguish this internal hook from a stable syscall tracepoint.

## Before you start

Complete [Lab 4.1](../04.1-maps-and-events/README.md), whose workload is
reused. This example is specific to x86-64 kernels exposing
`vmlinux:__do_sys_getpid` to bpftrace's fentry probe. Kernel internals can
change; BTF presence or a version number alone does not prove attachment.

## Steps

1. Prepare and probe the target:

   ```bash
   bash ~/shikumi-ebpf-labs/labs/13.1-advanced-fentry/setup.sh
   cd "${LAB_HOME:-$HOME/labs}/13.1"
   mkdir -p evidence
   make -C "${LAB_HOME:-$HOME/labs}/4.1" workload
   sudo -v
   sudo bpftrace -l 'fentry:vmlinux:__do_sys_getpid' | tee evidence/feature.txt
   ```

   The workload binary comes from Lab 4.1's work directory
   (`${LAB_HOME:-$HOME/labs}/4.1`); if you removed that directory after Lab
   4.1, rerun its setup and build first or the `make` above fails.

   If the exact target is absent, record it in your Lab 1.1 `support.txt`
   as `fentry=unsupported: <reason>` and stop here. Do not silently
   substitute a tracepoint and report fentry as working.

2. Attach and trigger 100 calls from one selected process:

   ```bash
   "${LAB_HOME:-$HOME/labs}/4.1/workload" 1 100 10000 5 > evidence/workload.log & target=$!
   set -o pipefail
   sudo bpftrace -B line -q fentry.bt "$target" 2> evidence/fentry.err | tee evidence/fentry.log
   wait "$target"
   bash ~/shikumi-ebpf-labs/bin/shikumi-check lab 13.1
   ```

   The tracer announces readiness and exits after 12 seconds. Inspect
   `evidence/fentry.err` if compilation or attachment fails. If startup is
   slow, increase the child's delay and the script's end interval.

## Checks

The target is listed and an actual fentry attachment counts all 100 controlled
calls. This is a feature test for this hook, not a blanket claim that all
trampoline, iterator, timer, or kfunc features work.

## Stretch challenge

Compare this fentry hook with the syscall tracepoint in Lab 6. Explain BTF
type information, kernel function stability, attachment overhead, and how you
would select and validate a different hook on another kernel.

## Cleanup

```bash
bash ~/shikumi-ebpf-labs/labs/13.1-advanced-fentry/cleanup.sh
```

The tracer closes its own attachment; evidence remains.

## Tested

Ubuntu 26.04.1 x86-64, kernel `7.0.0-42-generic` and bpftrace 0.25.0.
The fentry target was listed and counted 100 controlled calls; repeat cleanup
passed. Other advanced feature families were not tested.
