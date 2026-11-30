#!/usr/bin/env bash
set -euo pipefail
. "$(dirname -- "${BASH_SOURCE[0]}")/../../bin/lib.sh"

work="$LAB_HOME/7.1"
state="$work/netns.state"
ns_a=""
ns_b=""
policy_pid=""

if (( EUID == 0 )); then
  echo "Run this script as your regular user; it invokes sudo for specific operations." >&2
  exit 1
fi

read_name() {
  local marker="$1" value
  [[ -f "$state/$marker" && ! -L "$state/$marker" ]] || return 1
  IFS= read -r value < "$state/$marker"
  if [[ ! "$value" =~ ^shikumi7-${marker}-${UID}-[0-9]+$ ]]; then
    echo "Invalid namespace ownership record: $state/$marker" >&2
    return 1
  fi
  printf '%s\n' "$value"
}

read_names() {
  if [[ ! -d "$state" || -L "$state" ]]; then
    echo "Missing or invalid namespace state directory." >&2
    return 1
  fi
  ns_a="$(read_name a)" || { echo "Missing or invalid namespace A record." >&2; return 1; }
  ns_b="$(read_name b)" || { echo "Missing or invalid namespace B record." >&2; return 1; }
  if [[ "${ns_a##*-}" != "${ns_b##*-}" ]]; then
    echo "The namespace records do not belong to the same lab run." >&2
    return 1
  fi
}

create_namespace() {
  local marker="$1" name="$2"
  sudo ip netns add "$name"
  if ! printf '%s\n' "$name" > "$state/$marker"; then
    echo "Could not record ownership of $name; removing only that new namespace." >&2
    if ! sudo ip netns del "$name"; then
      echo "Remove the newly created namespace $name manually after checking its users." >&2
    fi
    return 1
  fi
}

up() {
  local token
  [[ -d "$work" ]] || { echo "Run Lab 7.1 setup first." >&2; return 1; }
  if ! mkdir -m 700 -- "$state"; then
    echo "Namespace state already exists; inspect it or run cleanup." >&2
    return 1
  fi
  token="${RANDOM}${RANDOM}$$"
  ns_a="shikumi7-a-${UID}-${token}"
  ns_b="shikumi7-b-${UID}-${token}"
  trap 'echo "Network setup was interrupted; run the lab cleanup script." >&2' ERR
  create_namespace a "$ns_a"
  create_namespace b "$ns_b"
  sudo ip -n "$ns_a" link set lo up
  sudo ip -n "$ns_b" link set lo up
  sudo ip -n "$ns_a" link add lab7a type veth peer name lab7b
  sudo ip -n "$ns_a" link set lab7b netns "$ns_b"
  sudo ip -n "$ns_a" addr add 198.18.7.1/30 dev lab7a
  sudo ip -n "$ns_b" addr add 198.18.7.2/30 dev lab7b
  sudo ip -n "$ns_a" link set lab7a up
  sudo ip -n "$ns_b" link set lab7b up
  trap - ERR
  printf 'Created isolated namespaces %s and %s.\n' "$ns_a" "$ns_b"
}

exercise() {
  local mode="$1" ready=0 status
  read_names
  mkdir -p -- "$work/evidence"
  if ! sudo ip netns exec "$ns_a" ping -n -c 1 -W 1 198.18.7.2 > "$work/evidence/$mode-before.log"; then
    echo "Baseline ping failed for $mode before attaching the policy; inspect $work/evidence/$mode-before.log." >&2
    return 1
  fi
  trap 'if [[ -n "$policy_pid" ]]; then if ! wait "$policy_pid"; then echo "Policy loader failed during cleanup." >&2; fi; fi' EXIT
  sudo ip netns exec "$ns_b" "$work/policy" "$work/policy.bpf.o" "$mode" lab7b 12 \
    > "$work/evidence/$mode-policy.log" 2> "$work/evidence/$mode-policy.err" &
  policy_pid=$!
  for ((i = 0; i < 100; i++)); do
    if grep -qx "READY mode=$mode" "$work/evidence/$mode-policy.log"; then
      ready=1
      break
    fi
    if ! kill -0 "$policy_pid" 2>/dev/null; then
      break
    fi
    sleep 0.1
  done
  if (( ! ready )); then
    echo "$mode did not attach; inspect $work/evidence/$mode-policy.err." >&2
    cat "$work/evidence/$mode-policy.err" >&2
    return 1
  fi
  if sudo ip netns exec "$ns_a" ping -n -c 1 -W 1 198.18.7.2 > "$work/evidence/$mode-during.log" 2>&1; then
    status=0
  else
    status=$?
  fi
  printf '%s\n' "$status" > "$work/evidence/$mode-during.status"
  if ! wait "$policy_pid"; then
    policy_pid=""
    cat "$work/evidence/$mode-policy.err" >&2
    return 1
  fi
  policy_pid=""
  trap - EXIT
  cat "$work/evidence/$mode-policy.log"
  if [[ "$status" != 1 ]]; then
    echo "Expected ping to report no reply, got exit status $status." >&2
    return 1
  fi
  if ! grep -Eq "^DROPPED mode=$mode count=[1-9][0-9]*$" "$work/evidence/$mode-policy.log"; then
    echo "The policy did not report a packet drop." >&2
    return 1
  fi
  if ! sudo ip netns exec "$ns_a" ping -n -c 1 -W 1 198.18.7.2 > "$work/evidence/$mode-after.log"; then
    echo "Recovery ping failed for $mode after detach; inspect $work/evidence/$mode-after.log." >&2
    return 1
  fi
  echo "$mode: baseline passed, ICMP was dropped, and connectivity recovered."
}

down() {
  local marker name pids listing
  if [[ -L "$state" ]]; then
    echo "Refusing to follow a symbolic-link namespace state directory." >&2
    return 1
  fi
  if [[ ! -d "$state" ]]; then
    echo "No Lab 7.1 namespace state exists."
    return 0
  fi
  for marker in b a; do
    [[ -f "$state/$marker" ]] || continue
    name="$(read_name "$marker")" || return 1
    listing="$(sudo ip netns list)"
    if awk -v name="$name" '$1 == name { found = 1 } END { exit !found }' <<< "$listing"; then
      pids="$(sudo ip netns pids "$name")"
      if [[ -n "$pids" ]]; then
        printf 'Refusing to delete %s; processes still use it: %s\n' "$name" "$pids" >&2
        return 1
      fi
      sudo ip netns del "$name"
      echo "Deleted owned namespace $name."
    else
      echo "Owned namespace $name is already absent."
    fi
    rm -- "$state/$marker"
  done
  rmdir -- "$state"
}

case "${1:-}" in
  up) [[ $# -eq 1 ]] || exit 2; up ;;
  xdp|tcx) [[ $# -eq 1 ]] || exit 2; exercise "$1" ;;
  names) [[ $# -eq 1 ]] || exit 2; read_names; printf '%s\n%s\n' "$ns_a" "$ns_b" ;;
  down) [[ $# -eq 1 ]] || exit 2; down ;;
  *) echo "Usage: bash network.sh up | xdp | tcx | names | down" >&2; exit 2 ;;
esac
