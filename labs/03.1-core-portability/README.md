# Lab 3.1: Build and carry a CO-RE object across kernels

**Module M03 - about 2 hours - [Lab index](../../README.md#lab-index)**

**Goal:** Compile an eBPF object once, load it with libbpf, observe a selected
process, and run that same object on a second compatible kernel.

## Before you start

Complete [Lab 2.1](../02.1-verifier-repair/README.md). Both kernel environments
need readable kernel BTF, libbpf, the exec tracepoint, and sufficient
privileges. Use Ubuntu 26.04 x86-64 with different running kernel releases.
Two VMs are recommended; alternatively, use one recoverable VM rebooted into
a different kernel, preserving the object and first-kernel evidence. Reboot
only with permission and recovery access. A container sharing the first VM's
kernel is not a second kernel.

The program reads `task_struct.tgid` with `BPF_CORE_READ`; libbpf uses the
object's BTF relocation information and the running kernel's BTF. The collector
filters in the kernel for the one PID you provide. A successful build alone
does not prove a successful relocation or attachment.

## Steps

1. On the first VM, build and record the object:

   ```bash
   bash ~/shikumi-ebpf-labs/labs/03.1-core-portability/setup.sh
   cd "${LAB_HOME:-$HOME/labs}/3.1"
   mkdir -p evidence/local
   make
   readelf -S core-exec.bpf.o | grep BTF
   sha256sum core-exec.bpf.o | tee artifact.sha256
   uname -r | tee evidence/local/kernel.txt
   ```

   `vmlinux.h` is generated from this VM's BTF. The userspace loader opens the
   **external** object passed on its command line; it does not embed it.

2. Authenticate sudo, start a controlled child, and attach before it executes
   `true`. The ten-second pause gives the loader time to attach:

   ```bash
   sudo -v
   (sleep 10; exec /usr/bin/true) & target=$!
   set -o pipefail
   sudo ./core-exec core-exec.bpf.o "$target" 15 | tee evidence/local/exec.log
   wait "$target"
   sha256sum -c artifact.sha256
   ```

   Confirm `READY` appears before `EVENT ... comm=true`. If attachment is
   slower than ten seconds, repeat with a longer sleep and a longer duration.
   The loader exits on its own and reports errors rather than treating a failed
   attachment as a successful observation.

3. Copy `core-exec.bpf.o`, `artifact.sha256`, the `core-exec` loader, and
   `event.h`/`core-exec.c` to the work directory
   `${LAB_HOME:-$HOME/labs}/3.1` on the second VM, creating it first if
   needed. Then change into it:

   ```bash
   mkdir -p "${LAB_HOME:-$HOME/labs}/3.1"
   cd "${LAB_HOME:-$HOME/labs}/3.1"
   ```

   Verify the SSH host key or use your VM provider's file-transfer mechanism.
   **Do not run `make` or recompile the BPF object on the second VM.** If the
   first loader binary cannot run there, compile only the userspace loader:

   ```bash
   cc -O2 -Wall -Wextra -o core-exec core-exec.c $(pkg-config --cflags --libs libbpf)
   ```

   If using one VM, leave these files and the first-kernel evidence in place
   across the authorized reboot instead of copying them. Then perform step 4
   without rebuilding the object.

4. On the second kernel, change into the work directory and verify and
   exercise the preserved object:

   ```bash
   cd "${LAB_HOME:-$HOME/labs}/3.1"
   mkdir -p evidence/second
   sha256sum -c artifact.sha256
   sha256sum core-exec.bpf.o | awk '{print $1}' > evidence/second/artifact.sha256
   uname -r | tee evidence/second/kernel.txt
   sudo -v
   (sleep 10; exec /usr/bin/true) & target=$!
   set -o pipefail
   sudo ./core-exec core-exec.bpf.o "$target" 15 | tee evidence/second/exec.log
   wait "$target"
   ```

   Transfer the `evidence/second` directory back under the first VM's
   `3.1/evidence/` if using two VMs. Retain the original object and do not
   overwrite evidence from a different run without reviewing it.

5. On the original VM, or on the same VM after its reboot:

   ```bash
   bash ~/shikumi-ebpf-labs/bin/shikumi-check lab 3.1
   ```

   If you rebooted the original VM, preserve the old Lab 0.1 VM report and
   regenerate it using the [Lab 0.1 instructions](../00.1-provision-and-verify/README.md)
   before running `shikumi-check all`. Its checker expects the running kernel.

## Checks

Both observations must succeed on different kernel releases, and the second
run must report the same SHA-256 object hash. If a second compatible kernel
is unavailable, record portability as **unverified**; the full check must
fail. CO-RE handles specific BTF-described layout differences, not missing
helpers, incompatible hooks, unsupported features, or arbitrary semantic
changes.

## Stretch challenge

Inspect the BTF and BTF.ext sections and identify the CO-RE field access in
`core-exec.bpf.c`. Compare the target field in each kernel's BTF. Explain why
rebuilding against the second kernel would not test object portability.

## Cleanup

```bash
bash ~/shikumi-ebpf-labs/labs/03.1-core-portability/cleanup.sh
```

The loader owns its link and maps and closes them on exit. Evidence and the
object remain for inspection; do not remove another application's pins.

## Tested

On Ubuntu 26.04.1 x86-64, with clang 21.1.8, bpftool 7.7.0, and libbpf
1.6.3, the same object observed the selected exec on `7.0.0-42-generic` and,
after a reboot of the same VM, `7.0.0-44-generic`. SHA-256 matched and the
full check passed. These are nearby releases in one kernel series;
compatibility with other kernels remains unverified.
