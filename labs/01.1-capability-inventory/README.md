# Lab 1.1: Build a capability inventory

**Module M01 - about 45 minutes - [Lab index](../../README.md#lab-index)**

**Goal:** Capture evidence about the VM, observe a controlled exec event, and
distinguish available features from untested or unsupported ones.

## Before you start

Complete [Lab 0.1](../00.1-provision-and-verify/README.md). Use a dedicated
VM with sudo. You will need two terminals connected to the same VM.

## Steps

1. Prepare the work directory and collect tool and kernel versions:

   ```bash
   bash ~/shikumi-ebpf-labs/labs/01.1-capability-inventory/setup.sh
   cd "${LAB_HOME:-$HOME/labs}/1.1"
   mkdir -p evidence
   uname -a > evidence/kernel.txt
   cat /etc/os-release > evidence/os-release.txt
   clang --version > evidence/clang.txt
   bpftool version > evidence/bpftool.txt
   bpftrace --version > evidence/bpftrace.txt 2>&1
   pkg-config --modversion libbpf > evidence/libbpf.txt
   ```

2. Authenticate sudo, then capture the feature probe and baseline programs.
   The exit status and stderr are kept even when the probe fails:

   ```bash
   sudo -v
   ```

   ```bash
   if sudo bpftool feature probe kernel > evidence/features.txt 2> evidence/features.err; then
     echo 0 > evidence/features.status
   else
     status=$?
     printf '%s\n' "$status" > evidence/features.status
     echo "Feature probe failed; inspect evidence/features.err." >&2
     cat evidence/features.err >&2
   fi
   sudo bpftool -j prog show > evidence/programs-before.json
   ```

   Also inspect `findmnt -t bpf,tracefs,securityfs`,
   `cat /proc/self/cgroup`, and, if readable,
   `cat /sys/kernel/security/lsm`. A program type in a probe is not proof
   that a specific hook can be attached with your current privileges.

3. In the first terminal, run the supplied tracer. It exits after 15 seconds:

   ```bash
   set -o pipefail
   if sudo bpftrace -B line -q exec-count.bt 2> evidence/exec.err | tee evidence/exec.txt; then
     echo "Tracer finished."
   else
     echo "Tracer failed; inspect evidence/exec.err." >&2
     cat evidence/exec.err >&2
   fi
   ```

   Once the first interval says it is ready, run this in the second terminal:

   ```bash
   for i in 1 2 3; do /usr/bin/true; sleep 1; done
   ```

   The output should include `@execs[true]` with a positive count. Other
   processes may also appear; this trace is not scoped to your shell.

4. After the tracer exits, capture the programs again and inspect both lists:

   ```bash
   sudo bpftool -j prog show > evidence/programs-after.json
   jq 'length' evidence/programs-before.json evidence/programs-after.json
   ```

   Other software may load or remove programs while you work. Identify the
   resources owned by your tracer instead of assuming every difference belongs
   to this lab.

5. Edit `support.txt` with what you found for tracing, XDP, TCX, BPF LSM,
   and fentry.
   Record `supported`, `unsupported: reason`, or `unverified: reason` for
   each, keeping the `key=value` format. A successfully observed exec event
   establishes `tracing=supported` for this experiment. State the scope of the
   observation; do not infer enforcement from an observation-only fallback.

   ```bash
   ${EDITOR:-nano} support.txt
   bash ~/shikumi-ebpf-labs/bin/shikumi-check lab 1.1
   ```

## Checks

The feature probe succeeded, both program inventories are valid JSON, the
controlled `true` event appears, and `support.txt` contains no placeholders.
The inventory is evidence of this VM and these credentials, not a guarantee
that every optional hook works.

## Stretch challenge

Compare `comm` with the full executable path. What could make process names
ambiguous or cause an event to be missing?

## Cleanup

The tracer exits on its own. If you interrupt the exercise early, stop the
tracer in its own terminal; do not kill other people's tracers.

```bash
bash ~/shikumi-ebpf-labs/labs/01.1-capability-inventory/cleanup.sh
```

The script keeps your evidence and support statement.

## Tested

Ubuntu 26.04.1 x86-64, kernel `7.0.0-42-generic`, bpftrace 0.25.0,
bpftool 7.7.0, libbpf 1.6.3, and clang 21.1.8. The feature probe, controlled
exec observation, checks, and repeat cleanup passed. This does not establish
support for the later networking or enforcement labs.
