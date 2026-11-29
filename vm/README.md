# Lab VM

Use a dedicated Ubuntu 26.04 LTS x86-64 VM, whether it is local or hosted.
Keep a recovery console and take a snapshot before changing kernel, mount, or
network settings. Do not run these exercises on a production host.

The initial sizing target is 2 vCPUs, 4 GB RAM, and 20 GB disk. This is a
starting point, not yet a tested minimum. The VM needs outbound access to
Ubuntu package repositories, and your user needs sudo access. On a public VM,
restrict inbound traffic with the provider's firewall.

Clone the repository in your home directory. Review and then run:

```bash
cd ~/shikumi-ebpf-labs
sudo bash vm/provision.sh
bash bin/shikumi-check env
```

The provisioning script installs system packages. APT may also upgrade their
dependencies, so review the script and take a snapshot first. It does not
reboot the VM, mount filesystems, or enable BPF LSM. The environment check only
checks prerequisites; actual load and attachment permissions are tested in the
labs. If BTF, a hook, or an active LSM is missing, record that fact rather than
treating an observation-only fallback as enforcement.

The CO-RE portability lab needs a second compatible kernel, either on another
VM or after an authorized reboot of a recoverable VM. Preserve the first
object and its evidence. A Kubernetes cluster is not required for the core VM
labs.
