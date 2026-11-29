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

echo "Packages installed. As your regular user, run: bash bin/shikumi-check env"
