# Lab 9.1: Build a bounded Go collector

**Module M09 - about 90 minutes - [Lab index](../../README.md#lab-index)**

**Goal:** Load an existing CO-RE object from Go, attach its tracepoint, decode
events, and report a bounded userspace queue's losses.

## Before you start

Build `core-exec.bpf.o` in [Lab 3.1](../03.1-core-portability/README.md) on
this VM; a second kernel is not required for this exercise. Go 1.25 or newer
and outbound access to the Go module proxy are needed. The pinned
[`cilium/ebpf`](https://github.com/cilium/ebpf) module is MIT-licensed.

The Go program loads the same **external** BPF object as Lab 3.1, sets its
single-PID filter, attaches the tracepoint, reads a ring buffer, and writes
JSON lines. It limits the userspace queue to 32 entries and reports overflow;
it exits nonzero if that queue drops events.

## Steps

1. Prepare, test, and build as your regular user:

   ```bash
   bash ~/shikumi-ebpf-labs/labs/09.1-go-collector/setup.sh
   cd "${LAB_HOME:-$HOME/labs}/9.1"
   mkdir -p evidence
   set -o pipefail
   go test ./... 2>&1 | tee evidence/unit-tests.log
   go build -o collector .
   sudo -v
   ```

   Save the unit-test output to `evidence/unit-tests.log`; the lab check
   verifies from that log that the tests passed.

2. Observe one controlled exec:

   ```bash
   (sleep 10; exec /usr/bin/true) & target=$!
   set -o pipefail
   sudo ./collector "${LAB_HOME:-$HOME/labs}/3.1/core-exec.bpf.o" "$target" 15 | tee evidence/events.jsonl
   wait "$target"
   bash ~/shikumi-ebpf-labs/bin/shikumi-check lab 9.1
   ```

   Confirm the `ready` record precedes the `exec` record. If attachment takes
   longer than ten seconds, repeat with a longer delay and duration.

3. Examine the `exec` and `summary` JSON. `dropped_user` counts only the
   bounded Go queue's overflow. The Lab 3.1 BPF object does **not** count
   ring-buffer reservation failures, so zero userspace drops does not prove
   zero kernel-side loss. Compare with the explicit loss accounting in
   [Lab 4.1](../04.1-maps-and-events/README.md).

## Checks

The Go unit tests pass, and the JSON contains the selected TGID's `true`
event and a one-event summary with zero userspace drops.

## Stretch challenge

Explain the trade-off between blocking the reader and dropping from a full
queue. Extend the producer and consumer to report both kernel and userspace
loss, and test shutdown while events are in flight.

## Cleanup

```bash
bash ~/shikumi-ebpf-labs/labs/09.1-go-collector/cleanup.sh
```

The collector exits after its deadline or on interruption and closes its link.
The source, module cache, and evidence are retained.

## Tested

Ubuntu 26.04.1 x86-64, kernel `7.0.0-42-generic`, Go 1.26.8 and
`cilium/ebpf` 0.22.0. The unit tests, attachment, selected event, JSON check,
and repeat cleanup passed.
