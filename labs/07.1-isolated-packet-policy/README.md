# Lab 7.1: XDP and TCX on isolated interfaces

**Module M07 - about 2 hours - [Lab index](../../README.md#lab-index)**

**Goal:** Compare packet decisions at XDP and TCX ingress without touching
the host's network interfaces or existing container/CNI attachments.

## Before you start

Complete [Lab 6.1](../06.1-latency-histograms/README.md). Use a dedicated VM
with sudo, `ip`, `ping`, XDP, and TCX support. Review `network.sh` and
`policy.bpf.c` before running them. The lab creates two uniquely named network
namespaces and a veth pair entirely inside them. It refuses to delete a
namespace while a process still uses it.

## Steps

1. Prepare the work directory and create the isolated network:

   ```bash
   bash ~/shikumi-ebpf-labs/labs/07.1-isolated-packet-policy/setup.sh
   cd "${LAB_HOME:-$HOME/labs}/7.1"
   make
   sudo -v
   bash ~/shikumi-ebpf-labs/labs/07.1-isolated-packet-policy/network.sh up
   ```

   The names are recorded under `netns.state/` in your work directory. If
   setup is interrupted, run the lab cleanup script before trying again.

2. Run the same ICMP-drop experiment once at XDP and once at TCX ingress:

   ```bash
   bash ~/shikumi-ebpf-labs/labs/07.1-isolated-packet-policy/network.sh xdp
   bash ~/shikumi-ebpf-labs/labs/07.1-isolated-packet-policy/network.sh tcx
   ```

   For each mode, the helper verifies a baseline ping, attaches a BPF link
   only to its own namespace's veth, attempts another ping, waits for the
   short-lived loader to detach, and checks that ping works again. It records
   the policy's drop counter and all ping output under `evidence/`.

   Record the TCX outcome in `support.txt`, copied into your work directory
   by setup: `tcx=supported` if the TCX run passed, or
   `tcx=unsupported: <reason>` if the kernel does not support TCX. If TCX
   is unsupported, the XDP evidence alone satisfies the check.

   ```bash
   ${EDITOR:-nano} support.txt
   bash ~/shikumi-ebpf-labs/bin/shikumi-check lab 7.1
   ```

3. Inspect the bounds checks and compare `XDP_DROP`/`XDP_PASS` with
   `TCX_DROP`/`TCX_PASS`. ARP and non-IPv4/non-ICMP packets are passed; this
   intentionally small example is not a production firewall.

## Checks

Both baseline and post-detach pings succeed; while each policy is attached,
the ping gets no reply and the program counts at least one drop. A failed
attachment is an error, not proof of enforcement. If TCX is unsupported,
`support.txt` records `tcx=unsupported: <reason>` and the XDP half alone
satisfies the check; do not present the XDP result as TCX support.

## Stretch challenge

Explain where XDP and TCX run in the receive path, what the program does with
short packets, and why parsing Ethernet plus IPv4 is not enough for every
encapsulation or fragmented-packet policy.

## Cleanup

```bash
bash ~/shikumi-ebpf-labs/labs/07.1-isolated-packet-policy/cleanup.sh
```

Cleanup removes only the namespaces recorded by this work directory and
refuses to delete one with running processes. Run it again to verify
idempotence. It keeps your code and evidence.

## Tested

Ubuntu 26.04.1 x86-64, kernel `7.0.0-42-generic`, clang 21.1.8 and libbpf
1.6.3. XDP and TCX both dropped the controlled ICMP packet, connectivity
recovered after detach, and host interface names were unchanged. Cleanup
also refused to remove a namespace while a test process was using it.
