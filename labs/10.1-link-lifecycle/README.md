# Lab 10.1: Pin, upgrade, and roll back a link

**Module M10 - about 2 hours - [Lab index](../../README.md#lab-index)**

**Goal:** Keep an owned TCX link alive across loader exits, update its program,
roll back, and remove only the lab's pin.

## Before you start

Complete [Lab 7.1](../07.1-isolated-packet-policy/README.md). TCX link
updates, `nsenter`, and a mounted bpffs are required. bpffs is mounted at
`/sys/fs/bpf` by `vm/provision.sh`; if it is not mounted, mount it with
`sudo mount -t bpf bpf /sys/fs/bpf` and make it persistent with the fstab
entry `bpf /sys/fs/bpf bpf defaults 0 0`. The lifecycle helper checks the
mount and refuses to proceed without it. The experiment uses only Lab 7.1's
isolated veth, never a host or CNI interface. Review `lifecycle.sh` before
running it. A pinned link can outlive its creating process. The manager
enters only the network namespace so it retains the host's bpffs mount;
`ip netns exec` can present a different `/sys` mount. Link inspection
reports the namespace-relative interface index without mistaking it for an
unrelated host interface.

## Steps

1. Prepare the lifecycle lab and a fresh Lab 7.1 network:

   ```bash
   bash ~/shikumi-ebpf-labs/labs/10.1-link-lifecycle/setup.sh
   cd "${LAB_HOME:-$HOME/labs}/10.1"
   make
   sudo -v
   bash ~/shikumi-ebpf-labs/labs/07.1-isolated-packet-policy/network.sh up
   ```

   If Lab 7.1 has existing namespace state, inspect and clean it up first;
   never reuse or modify an unrelated network.

2. Attach a pass policy and pin its link in a uniquely named lab-owned bpffs
   directory. The loader exits before the script records the link and ping:

   ```bash
   bash ~/shikumi-ebpf-labs/labs/10.1-link-lifecycle/lifecycle.sh start
   ```

3. Replace the linked program with the ICMP-drop version, then roll back to
   the pass version. The link stays the same while the program IDs change:

   ```bash
   bash ~/shikumi-ebpf-labs/labs/10.1-link-lifecycle/lifecycle.sh upgrade
   bash ~/shikumi-ebpf-labs/labs/10.1-link-lifecycle/lifecycle.sh rollback
   bash ~/shikumi-ebpf-labs/bin/shikumi-check lab 10.1
   ```

   Inspect the three `link-*.json` files and ping results in `evidence/`.
   The update uses `bpf_link_update`; this is not a claim that every link
   type or every map-schema change can be upgraded the same way.

## Checks

The pass policy survives its loader, the drop version blocks the controlled
ping, and rollback restores it. All three snapshots have the same link ID
and different adjacent program IDs.

## Stretch challenge

Explain the independent lifetimes of a userspace file descriptor, a bpffs
pin, a link, a program, and a map. Discuss compatibility checks, schema
migration, traffic during rollout, and why rollback needs a tested prior
artifact rather than just a version label.

## Cleanup

Unpin the link **before** deleting the Lab 7.1 namespaces:

```bash
bash ~/shikumi-ebpf-labs/labs/10.1-link-lifecycle/cleanup.sh
bash ~/shikumi-ebpf-labs/labs/10.1-link-lifecycle/cleanup.sh
bash ~/shikumi-ebpf-labs/labs/07.1-isolated-packet-policy/cleanup.sh
```

Only the exact recorded link and empty pin directory are removed. Cleanup
does not touch other BPF pins. Evidence is retained.

## Tested

Ubuntu 26.04.1 x86-64, kernel `7.0.0-42-generic`, clang 21.1.8 and libbpf
1.6.3. The pinned TCX link survived the loader, changed programs on upgrade
and rollback, and was removed with repeatable cleanup.
