# Shikumi Labs - eBPF: From Theory to Practice

Hands-on Linux observability, networking, and security with eBPF. The labs
are public and may be used for learning at no charge; see [LICENSE](LICENSE).

**Status:** All listed labs have been exercised on an Ubuntu VM. Lab 3.1
passed with the same object on kernels `7.0.0-42-generic` and
`7.0.0-44-generic`; compatibility with other kernels, fresh-VM provisioning,
the stated minimum VM size, and optional Kubernetes work remain unverified.

## What you need

- A dedicated Ubuntu 26.04 LTS x86-64 VM with sudo, outbound package access,
  and a recovery console. Start with at least 2 vCPUs, 4 GB RAM, and 20 GB
  disk; these requirements still need VM validation.
- A VM snapshot or other way to recover it. Do not use a production or shared
  machine: later labs load kernel programs and change isolated network state.
- Kernel BTF at `/sys/kernel/btf/vmlinux`. Individual labs also check their
  own hook, privilege, and kernel-feature requirements.
- A second compatible kernel is needed for the CO-RE portability experiment.
  BPF LSM and TCX depend on the actual kernel and its configuration.

See [VM setup](vm/README.md). A container does not provide an independent
kernel and is not a substitute for the lab VM.

## Get started

Inside your VM, as a regular sudo-capable user:

```bash
sudo apt-get update
sudo apt-get install -y git
git clone https://github.com/vbhandari/shikumi-ebpf-labs.git
cd ~/shikumi-ebpf-labs
```

Review the provisioning script before running it. It installs the course
tools on the VM:

```bash
sudo bash vm/provision.sh
bash bin/shikumi-check env
```

Begin with [Lab 0.1](labs/00.1-provision-and-verify/README.md). The commands
assume the clone is at `~/shikumi-ebpf-labs`; adjust that path if necessary.

## How the labs work

Each lab has a goal, prerequisites, steps, checks, a stretch challenge, and
cleanup instructions. Its `setup.sh` copies starter files into
`~/labs/<lab-id>` without overwriting existing learner work. Set `LAB_HOME`
before running a lab script to choose another working directory.

Run a single lab check with `bash bin/shikumi-check lab 1.1`. The `all`
command is intended for a completed course run: it reports missing planned
labs and incomplete learner work as failures. Cleanup scripts must only touch
resources owned by their lab and must be safe to repeat.

## Lab index

| Module | Lab | Focus | Status |
| --- | --- | --- | --- |
| Orientation | [0.1](labs/00.1-provision-and-verify/README.md) | Provision and verify the lab VM | Workflow tested; fresh provisioning unverified |
| 01 | [1.1](labs/01.1-capability-inventory/README.md) | Inventory capabilities and observe an exec event | Tested on reference VM |
| 02 | [2.1](labs/02.1-verifier-repair/README.md) | Verifier failures and repairs | Tested on reference VM |
| 03 | [3.1](labs/03.1-core-portability/README.md) | CO-RE build, loader, and portability | Same object tested on two kernel releases |
| 04 | [4.1](labs/04.1-maps-and-events/README.md) | Maps and event transport | Tested on reference VM |
| 05 | [5.1](labs/05.1-tracing-attribution/README.md) | Tracing and attribution | Tested on reference VM |
| 06 | [6.1](labs/06.1-latency-histograms/README.md) | Latency and histograms | Tested on reference VM |
| 07 | [7.1](labs/07.1-isolated-packet-policy/README.md) | Isolated networking and packet policy | Tested on reference VM |
| 08 | [8.1](labs/08.1-scoped-lsm/README.md) | Scoped BPF LSM policy | Tested on reference VM |
| 09 | [9.1](labs/09.1-go-collector/README.md) | Go integration | Tested on reference VM |
| 10 | [10.1](labs/10.1-link-lifecycle/README.md) | Lifecycle and upgrades | Tested on reference VM |
| 11 | [11.1](labs/11.1-diagnostics-performance/README.md) | Testing and performance | Tested on reference VM |
| 12 | [12.1](labs/12.1-container-aware-agent/README.md) | Staged agent capstone | Host and Docker stages tested; Kubernetes optional and unverified |
| A | [13.1](labs/13.1-advanced-fentry/README.md) | Feature-gated fentry tracing | Tested on reference VM |

## Safety and verification

Run the labs only on a VM you own or are authorized to administer. Restrict
inbound access on public VMs, and keep an out-of-band console available.
Networking labs must use their own namespaces and interfaces; they must never
replace a host or CNI attachment. Optional features are reported as
unsupported when absent, not counted as passed.

Kernel version, tool versions, feature availability, and verification status
will be recorded with each completed lab. No lab is marked tested until its
learner workflow has actually been run on the stated environment.
Provisioning installs the latest packages from the Ubuntu 26.04
repositories; the versions named in each lab's Tested section are the ones
the lab was validated against, so a fresh provision may install newer
versions.
