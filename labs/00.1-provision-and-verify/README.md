# Lab 0.1: Provision and verify the lab VM

**Orientation - about 30 minutes - [Lab index](../../README.md#lab-index)**

**Goal:** Prepare a dedicated Ubuntu 26.04 x86-64 VM and record the actual
kernel and BTF prerequisites.

## Before you start

Use a VM you can administer and recover, not a production or shared system.
Read [VM setup](../../vm/README.md), clone this repository, and review and run
`sudo bash ~/shikumi-ebpf-labs/vm/provision.sh` on the VM.

## Steps

1. Check the installed environment:

   ```bash
   bash ~/shikumi-ebpf-labs/bin/shikumi-check env
   ```

   Resolve any required failure before continuing. This check does not claim
   that a particular eBPF program can load or attach.

2. Set up your working directory:

   ```bash
   bash ~/shikumi-ebpf-labs/labs/00.1-provision-and-verify/setup.sh
   cd "${LAB_HOME:-$HOME/labs}/0.1"
   ```

3. Record the machine you are actually using:

   ```bash
   {
     . /etc/os-release
     printf 'os_id=%s\nos_version=%s\n' "$ID" "$VERSION_ID"
     printf 'architecture=%s\nkernel=%s\n' "$(uname -m)" "$(uname -r)"
     if test -r /sys/kernel/btf/vmlinux; then
       printf 'btf=present\n'
     else
       printf 'btf=missing\n'
     fi
   } | tee vm-report.txt
   ```

   Compare the result with `vm-report.example.txt`, copied into this
   directory by setup, to check the format.

4. Verify the report:

   ```bash
   bash ~/shikumi-ebpf-labs/bin/shikumi-check lab 0.1
   ```

## Checks

The report identifies Ubuntu 26.04, x86-64, the running kernel, and readable
kernel BTF. The checker compares the recorded kernel with this VM, not with a
fixed kernel-version string.

## Stretch challenge

Find the VM's recovery console and snapshot controls. Explain why a container
is not an independent kernel for these labs.

## Cleanup

```bash
bash ~/shikumi-ebpf-labs/labs/00.1-provision-and-verify/cleanup.sh
```

The script keeps your report and installed tools. Shut down the VM using your
VM provider's normal controls when you are finished.

## Tested

Ubuntu 26.04.1 x86-64, kernel `7.0.0-42-generic`. The report, checks, and
repeat cleanup passed; provisioning was rerun on an already prepared VM
without package changes. A clean-slate provisioning run is not yet verified.
