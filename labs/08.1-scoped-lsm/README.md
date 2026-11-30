# Lab 8.1: Enforce a narrowly scoped BPF LSM rule

**Module M08 - about 2 hours - [Lab index](../../README.md#lab-index)**

**Goal:** Deny one controlled process's open of one lab-owned file, verify
that another process is unaffected, and confirm access recovers on detach.

## Before you start

Complete [Lab 7.1](../07.1-isolated-packet-policy/README.md). Work only on a
dedicated VM with a recovery console. BPF LSM must be active in
`/sys/kernel/security/lsm`; the lab does not alter boot settings or reboot
the machine. An observation-only trace is not a substitute for enforcement.

The rule matches **both** the target TGID and the fixture's device/inode,
and lasts only while its unpinned BPF link is open. Do not select another
process or a system file. A kernel-field read failure fails closed only for
the selected process and is counted separately.

## Steps

1. Prepare and examine the program and helper:

   ```bash
   bash ~/shikumi-ebpf-labs/labs/08.1-scoped-lsm/setup.sh
   cd "${LAB_HOME:-$HOME/labs}/8.1"
   make
   sudo -v
   cat /sys/kernel/security/lsm
   ```

2. Run the controlled exercise:

   ```bash
   bash ~/shikumi-ebpf-labs/labs/08.1-scoped-lsm/exercise.sh
   bash ~/shikumi-ebpf-labs/bin/shikumi-check lab 8.1
   ```

   The helper reads `protected.txt`, starts a child that will open it, attaches
   the rule for that child's TGID and this fixture's inode, and reads the file
   successfully from a separate process while the rule is attached. The child
   receives `EPERM`; after the loader exits, the file is readable again.

3. Inspect `evidence/blocked.err` and `evidence/policy.log`. The denial count
   is an in-kernel map, not an audit event stream. Losing or failing to read
   telemetry must not be confused with whether enforcement happened.

## Checks

The target gets `EPERM`, the BPF program counts the denial with no kernel
field-read errors, and independent reads succeed during and after enforcement.
If the LSM or hook is unavailable, the exercise fails explicitly; record it
in your Lab 1.1 `support.txt` as `bpf_lsm=unsupported: <reason>` or
`bpf_lsm=unverified: <reason>`.

## Stretch challenge

Explain why TGIDs can be reused and why a short-lived lab rule is not a
production identity policy. Discuss hard links, inode reuse, mount namespaces,
previous LSM return values, and how to design reliable audit-loss accounting.

## Cleanup

```bash
bash ~/shikumi-ebpf-labs/labs/08.1-scoped-lsm/cleanup.sh
```

The loader exits automatically and closes its link. If interrupted, stop only
the loader you started and verify the fixture is readable. Your evidence is
kept; no LSM boot configuration is changed.

## Tested

Ubuntu 26.04.1 x86-64, kernel `7.0.0-42-generic`, clang 21.1.8 and libbpf
1.6.3, with BPF LSM active. The selected child received `EPERM`, another
reader succeeded, the guard counted one denial with no field-read errors,
and access recovered after detach.
