#!/usr/bin/env bash

cgroup_for_pid() {
  local pid="$1" relative resolved
  if [[ ! "$pid" =~ ^[1-9][0-9]*$ ]]; then
    echo "Invalid host PID." >&2
    return 1
  fi
  if [[ "$(findmnt -rn -o FSTYPE --target /sys/fs/cgroup)" != cgroup2 ]]; then
    echo "This exercise requires cgroup v2 at /sys/fs/cgroup." >&2
    return 1
  fi
  relative="$(awk -F: '$1 == "0" && $2 == "" { print $3 }' "/proc/$pid/cgroup")"
  if [[ "$relative" != /* || "$relative" == *".."* ]]; then
    echo "Cannot determine a safe cgroup v2 path for PID $pid." >&2
    return 1
  fi
  resolved="$(realpath -e "/sys/fs/cgroup$relative")"
  if [[ "$resolved" != /sys/fs/cgroup && "$resolved" != /sys/fs/cgroup/* ]]; then
    echo "Cgroup path resolved outside the cgroup filesystem." >&2
    return 1
  fi
  stat -c '%i' -- "$resolved"
}

wait_for_agent() {
  local file="$1" pid="$2" ready=0
  for ((i = 0; i < 50; i++)); do
    if grep -Fq '"type":"ready"' "$file"; then ready=1; break; fi
    if ! kill -0 "$pid" 2>/dev/null; then break; fi
    sleep 0.1
  done
  if (( ! ready )); then
    echo "Agent did not become ready; inspect its error log." >&2
    return 1
  fi
}
