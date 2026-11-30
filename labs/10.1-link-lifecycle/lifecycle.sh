#!/usr/bin/env bash
set -euo pipefail
. "$(dirname -- "${BASH_SOURCE[0]}")/../../bin/lib.sh"

work="$LAB_HOME/10.1"
state="$work/link.state"
network="$SHIKUMI_REPO/labs/07.1-isolated-packet-policy/network.sh"
ns_a=""
ns_b=""
pin_dir=""

if (( EUID == 0 )); then
  echo "Run this script as your regular user; it invokes sudo for specific operations." >&2
  exit 1
fi

network_names() {
  local names
  local -a lines
  names="$(bash "$network" names)"
  mapfile -t lines <<< "$names"
  if (( ${#lines[@]} != 2 )); then
    echo "Expected two owned Lab 7.1 namespaces." >&2
    return 1
  fi
  ns_a="${lines[0]}"
  ns_b="${lines[1]}"
}

read_state() {
  local recorded_a recorded_b
  if [[ ! -d "$state" || -L "$state" ]]; then
    echo "Missing or invalid link state directory." >&2
    return 1
  fi
  for file in pin a b; do
    if [[ ! -f "$state/$file" || -L "$state/$file" ]]; then
      echo "Missing or invalid ownership record: $state/$file" >&2
      return 1
    fi
  done
  IFS= read -r pin_dir < "$state/pin"
  IFS= read -r recorded_a < "$state/a"
  IFS= read -r recorded_b < "$state/b"
  if [[ ! "$pin_dir" =~ ^/sys/fs/bpf/shikumi10-${UID}-[0-9]+$ ||
        ! "$recorded_a" =~ ^shikumi7-a-${UID}-[0-9]+$ ||
        ! "$recorded_b" =~ ^shikumi7-b-${UID}-[0-9]+$ ||
        "${pin_dir##*-}" != "${recorded_a##*-}" ||
        "${recorded_a##*-}" != "${recorded_b##*-}" ]]; then
    echo "Invalid link ownership records." >&2
    return 1
  fi
  if [[ "${1:-}" == require-network ]]; then
    network_names
    if [[ "$ns_a" != "$recorded_a" || "$ns_b" != "$recorded_b" ]]; then
      echo "The current network does not match this pinned link." >&2
      return 1
    fi
  fi
}

start() {
  [[ -d "$work" ]] || { echo "Run Lab 10.1 setup first." >&2; return 1; }
  network_names
  if [[ "$(findmnt -rn -o FSTYPE --target /sys/fs/bpf)" != bpf ]]; then
    echo "/sys/fs/bpf is not a BPF filesystem; mount it as described in the Lab 10.1 README." >&2
    return 1
  fi
  pin_dir="/sys/fs/bpf/shikumi10-${UID}-${ns_a##*-}"
  if ! mkdir -m 700 -- "$state"; then
    echo "Link state already exists; inspect it or run cleanup." >&2
    return 1
  fi
  if ! { printf '%s\n' "$pin_dir" > "$state/pin" &&
         printf '%s\n' "$ns_a" > "$state/a" &&
         printf '%s\n' "$ns_b" > "$state/b"; }; then
    for file in pin a b; do
      if [[ -f "$state/$file" ]]; then rm -- "$state/$file"; fi
    done
    rmdir -- "$state"
    echo "Could not record pin ownership." >&2
    return 1
  fi
  if ! sudo mkdir -- "$pin_dir"; then
    rm -- "$state/pin" "$state/a" "$state/b"
    rmdir -- "$state"
    echo "Could not create a new owned pin directory." >&2
    return 1
  fi
  mkdir -p -- "$work/evidence"
  echo "If this step fails, run the Lab 10.1 cleanup script." >&2
  if ! sudo ip netns exec "$ns_a" ping -n -c 1 -W 1 198.18.7.2 > "$work/evidence/before.log"; then
    echo "Baseline ping failed before attaching the pass policy; inspect $work/evidence/before.log." >&2
    return 1
  fi
  sudo nsenter --net="/run/netns/$ns_b" -- "$work/manager" attach "$work/versions.bpf.o" lab7b "$pin_dir/link" pass
  if ! sudo "$work/manager" show "$pin_dir/link" > "$work/evidence/link-pass.json"; then
    echo "Link inspection failed after attaching the pass policy." >&2
    return 1
  fi
  if ! sudo ip netns exec "$ns_a" ping -n -c 1 -W 1 198.18.7.2 > "$work/evidence/pass.log"; then
    echo "Ping failed while the pass policy was attached; inspect $work/evidence/pass.log." >&2
    return 1
  fi
  echo "Pass policy remains attached after its loader exited."
}

change() {
  local mode="$1" label="$2" status
  read_state require-network
  sudo nsenter --net="/run/netns/$ns_b" -- "$work/manager" update "$work/versions.bpf.o" "$pin_dir/link" "$mode"
  if ! sudo "$work/manager" show "$pin_dir/link" > "$work/evidence/link-$label.json"; then
    echo "Link inspection failed after the $label step." >&2
    return 1
  fi
  if [[ "$mode" == drop ]]; then
    if sudo ip netns exec "$ns_a" ping -n -c 1 -W 1 198.18.7.2 > "$work/evidence/drop.log" 2>&1; then
      status=0
    else
      status=$?
    fi
    printf '%s\n' "$status" > "$work/evidence/drop.status"
    if [[ "$status" != 1 ]]; then
      echo "Expected the upgraded policy to drop ping; status was $status." >&2
      return 1
    fi
    echo "Upgraded policy dropped the controlled ICMP packet."
  else
    if ! sudo ip netns exec "$ns_a" ping -n -c 1 -W 1 198.18.7.2 > "$work/evidence/rollback.log"; then
      echo "Recovery ping failed after rollback; inspect $work/evidence/rollback.log." >&2
      return 1
    fi
    echo "Rollback restored connectivity."
  fi
}

cleanup() {
  if [[ -L "$state" ]]; then
    echo "Refusing to follow a symbolic-link state directory." >&2
    return 1
  fi
  if [[ ! -d "$state" ]]; then
    echo "No Lab 10.1 pinned link state exists."
    return 0
  fi
  read_state
  if [[ -L "$pin_dir" ]]; then
    echo "Refusing to follow a symbolic-link pin directory." >&2
    return 1
  fi
  if sudo test -e "$pin_dir/link"; then
    sudo rm -- "$pin_dir/link"
    echo "Unpinned the owned link."
  fi
  if sudo test -d "$pin_dir"; then
    sudo rmdir -- "$pin_dir"
  fi
  rm -- "$state/pin" "$state/a" "$state/b"
  rmdir -- "$state"
}

case "${1:-}" in
  start) [[ $# -eq 1 ]] || exit 2; start ;;
  upgrade) [[ $# -eq 1 ]] || exit 2; change drop drop ;;
  rollback) [[ $# -eq 1 ]] || exit 2; change pass rollback ;;
  cleanup) [[ $# -eq 1 ]] || exit 2; cleanup ;;
  *) echo "Usage: bash lifecycle.sh start | upgrade | rollback | cleanup" >&2; exit 2 ;;
esac
