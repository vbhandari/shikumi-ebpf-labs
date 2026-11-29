# Lab 5.1: Attribute a connection attempt

**Module M05 - about 75 minutes - [Lab index](../../README.md#lab-index)**

**Goal:** Correlate syscall entry and exit for a selected process and
distinguish an attempted connection from a successful one.

## Before you start

Complete [Lab 4.1](../04.1-maps-and-events/README.md). The VM needs bpftrace
and the `sys_enter_connect` and `sys_exit_connect` tracepoints. This exercise
uses only loopback port zero, not an external network service.

## Steps

1. Prepare and examine the workload and `connect.bt`:

   ```bash
   bash ~/shikumi-ebpf-labs/labs/05.1-tracing-attribution/setup.sh
   cd "${LAB_HOME:-$HOME/labs}/5.1"
   mkdir -p evidence
   make
   sudo -v
   ```

2. The controlled child waits ten seconds, then attempts a connection to
   `127.0.0.1:0`, which should be refused. Trace only that child's TGID:

   ```bash
   (sleep 10; exec ./connect-attempt) > evidence/workload.log & target=$!
   set -o pipefail
   sudo bpftrace -B line -q connect.bt "$target" 2> evidence/trace.err | tee evidence/trace.log
   wait "$target"
   cat evidence/workload.log
   bash ~/shikumi-ebpf-labs/bin/shikumi-check lab 5.1
   ```

   The tracer reports readiness after its first interval and exits after 15
   seconds. If it fails, inspect `evidence/trace.err`. If readiness comes
   after the attempt, repeat with a longer child delay and adjust the script's
   end interval accordingly.

3. Compare the entry and exit TGID and TID, file descriptor, return value, and
   elapsed time. The kernel return `-111` corresponds to `ECONNREFUSED` on
   this Linux target; the userspace call reports `-1` and sets `errno` to 111.

## Checks

An entry and a refused exit are paired by thread, and the controlled workload
records the refusal. A syscall entry alone is not evidence that a remote
service received a request or that a connection succeeded.

## Stretch challenge

Explain why the key is TID rather than TGID. Identify possible missing or
stale start entries and discuss PID reuse, file-descriptor reuse, process
names, and why reading an arbitrary userspace pointer requires care.

## Cleanup

```bash
bash ~/shikumi-ebpf-labs/labs/05.1-tracing-attribution/cleanup.sh
```

Stop only this tracer in its own terminal if interrupted. Evidence is kept.

## Tested

Ubuntu 26.04.1 x86-64, kernel `7.0.0-42-generic` and bpftrace 0.25.0.
The entry and refused exit were correlated, and the checks and repeat
cleanup passed.
