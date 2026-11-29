# Lab 2.1: Read a verifier rejection and repair it

**Module M02 - about 75 minutes - [Lab index](../../README.md#lab-index)**

**Goal:** Distinguish a verifier rejection from a compiler or permission error,
then load a repaired program.

## Before you start

Complete [Lab 1.1](../01.1-capability-inventory/README.md). Work on the
dedicated VM. The loader opens and closes an object without attaching or
pinning it; a successful load is not proof of an attachment.

## Steps

1. Prepare and compile both programs:

   ```bash
   bash ~/shikumi-ebpf-labs/labs/02.1-verifier-repair/setup.sh
   cd "${LAB_HOME:-$HOME/labs}/2.1"
   mkdir -p evidence
   make
   sudo -v
   ```

2. Load `invalid.bpf.o`. A nonzero result is expected, but the reason matters:

   ```bash
   if sudo ./load-bpf invalid.bpf.o > evidence/invalid.log 2>&1; then
     echo "Unexpected: the invalid program loaded." >&2
   else
     cat evidence/invalid.log
   fi
   ```

   Find the instruction that reads from a scalar rather than an authorized
   pointer. A missing privilege or a missing BPF feature is not the expected
   verifier rejection. The hex value is deliberately not a kernel pointer.

3. Repair `fixed.bpf.c` without reading that address. An eBPF tracepoint
   program can simply return zero when it has nothing to do. Rebuild and load
   the repaired object:

   ```bash
   ${EDITOR:-nano} fixed.bpf.c
   make fixed.bpf.o
   sudo ./load-bpf fixed.bpf.o > evidence/fixed.log 2>&1
   cat evidence/fixed.log
   bash ~/shikumi-ebpf-labs/bin/shikumi-check lab 2.1
   ```

   A [worked repair](solutions/fixed.bpf.c) is available if you get stuck.
   Do not copy the invalid pointer into a real program.

## Checks

The invalid load reached the verifier and reports an invalid scalar access;
the repaired object loads successfully. Both objects are closed immediately,
so no live BPF program is left behind.

## Stretch challenge

Explain why the compiler accepts the first program but the kernel rejects it.
Investigate how the verifier tracks bounds and pointer provenance. Propose a
valid way to obtain a kernel value instead of inventing an address.

## Cleanup

```bash
bash ~/shikumi-ebpf-labs/labs/02.1-verifier-repair/cleanup.sh
```

Evidence and your edits are preserved. `make clean` in the work directory
removes only generated binaries and objects.

## Tested

Ubuntu 26.04.1 x86-64, kernel `7.0.0-42-generic`, clang 21.1.8 and libbpf
1.6.3. The invalid scalar read was rejected, the repaired program loaded,
and the checks and repeat cleanup passed.
