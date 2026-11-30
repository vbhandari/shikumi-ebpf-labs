#!/usr/bin/env bash
set -euo pipefail

if (( EUID != 0 )); then
  echo "Run this script with sudo on the dedicated lab VM." >&2
  exit 1
fi

if [[ ! -r /etc/os-release ]]; then
  echo "Cannot identify the operating system: /etc/os-release is missing." >&2
  exit 1
fi
# shellcheck source=/dev/null
. /etc/os-release
if [[ "${ID:-}" != ubuntu || "${VERSION_ID:-}" != 26.04 ]]; then
  echo "This provisioning script targets Ubuntu 26.04; found ${PRETTY_NAME:-unknown}." >&2
  exit 1
fi
if [[ "$(uname -m)" != x86_64 ]]; then
  echo "The reference environment is x86-64; this architecture is not yet verified." >&2
  exit 1
fi

export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y --no-install-recommends \
  git curl ca-certificates jq \
  build-essential clang llvm pkg-config \
  libbpf-dev libelf-dev zlib1g-dev bpftool bpftrace dwarves linux-perf \
  iproute2 iputils-ping util-linux iperf3 python3 golang-go

# Lab 10.1 pins BPF links under /sys/fs/bpf, so the BPF filesystem must be
# mounted. Mount it now and persist it across reboots; the mount is
# idempotent, so rerunning provisioning is safe.
mkdir -p /sys/fs/bpf
if ! findmnt -rn -o FSTYPE --target /sys/fs/bpf | grep -qx bpf; then
  mount -t bpf bpf /sys/fs/bpf
fi
if ! grep -Eq '^bpf[[:space:]]+/sys/fs/bpf[[:space:]]+bpf[[:space:]]' /etc/fstab; then
  printf 'bpf /sys/fs/bpf bpf defaults 0 0\n' >> /etc/fstab
fi

# Lab 9.1 needs Go 1.25 or newer; fail loudly here instead of letting the
# Lab 9.1 build fail later with an obscure module error.
go_version="$(go version 2>/dev/null | awk '{print $3}')" || go_version=""
if [[ -z "$go_version" || "$(printf '%s\n%s\n' "$go_version" go1.25 | sort -V | head -n 1)" != go1.25 ]]; then
  echo "Go 1.25 or newer is required; found ${go_version:-not installed}." >&2
  exit 1
fi

echo "Packages installed. As your regular user, run: bash bin/shikumi-check env"
