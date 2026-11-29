#!/usr/bin/env bash
set -euo pipefail
set -o noclobber
. "$(dirname -- "${BASH_SOURCE[0]}")/../../bin/lib.sh"
. "$(dirname -- "${BASH_SOURCE[0]}")/scope.sh"

work="$LAB_HOME/12.1"
state="$work/container.state"
label_key="org.shikumi.ebpf-lab"
token=""
name=""
tag=""
collector=""

if (( EUID == 0 )); then
  echo "Run this script as your regular user; it invokes sudo for specific operations." >&2
  exit 1
fi

read_state() {
  if [[ ! -d "$state" || -L "$state" ]]; then
    echo "Missing or invalid container state directory." >&2
    return 1
  fi
  for file in token name tag; do
    if [[ ! -f "$state/$file" || -L "$state/$file" ]]; then
      echo "Missing or invalid ownership record: $state/$file" >&2
      return 1
    fi
  done
  IFS= read -r token < "$state/token"
  IFS= read -r name < "$state/name"
  IFS= read -r tag < "$state/tag"
  if [[ ! "$token" =~ ^[a-f0-9]{32}$ ||
        "$name" != "shikumi-ebpf-12-${UID}-${token}" ||
        "$tag" != "shikumi-ebpf-12-${UID}:${token}" ]]; then
    echo "Invalid container ownership records." >&2
    return 1
  fi
}

finish() {
  if [[ -n "$collector" ]]; then
    if ! wait "$collector"; then echo "Container agent failed." >&2; fi
  fi
}

run() {
  local cid host_pid cgroup exit_code running existing logs
  command -v docker >/dev/null || { echo "Docker is required for this stage." >&2; return 1; }
  sudo docker info --format '{{.ServerVersion}}' >/dev/null
  mkdir -p -- "$work/evidence"
  for file in container-events.jsonl container-meta.json container-workload.log container-agent.err; do
    if [[ -e "$work/evidence/$file" || -L "$work/evidence/$file" ]]; then
      echo "Preserve or move existing container evidence first." >&2
      return 1
    fi
  done
  token="$(tr -d '-' < /proc/sys/kernel/random/uuid)"
  name="shikumi-ebpf-12-${UID}-${token}"
  tag="shikumi-ebpf-12-${UID}:${token}"
  existing="$(sudo docker image ls -q --no-trunc --filter "reference=$tag")"
  if [[ -n "$existing" ]]; then echo "The generated image tag already exists; refusing to overwrite it." >&2; return 1; fi
  existing="$(sudo docker container ls -aq --no-trunc --filter "name=^/${name}$")"
  if [[ -n "$existing" ]]; then echo "The generated container name already exists." >&2; return 1; fi
  if ! mkdir -m 700 -- "$state"; then
    echo "Container state already exists; inspect it or run cleanup." >&2
    return 1
  fi
  if ! { printf '%s\n' "$token" > "$state/token" &&
         printf '%s\n' "$name" > "$state/name" &&
         printf '%s\n' "$tag" > "$state/tag"; }; then
    for file in token name tag; do
      if [[ -f "$state/$file" ]]; then rm -- "$state/$file"; fi
    done
    rmdir -- "$state"
    echo "Could not record container ownership." >&2
    return 1
  fi
  echo "If this stage fails, run the Lab 12.1 cleanup script." >&2
  tar -C "$work" -cf "$state/rootfs.tar" fixture
  sudo docker import --change "LABEL $label_key=$token" "$state/rootfs.tar" "$tag" > "$state/image-id"
  rm -- "$state/rootfs.tar"
  cid="$(sudo docker create --name "$name" --label "$label_key=$token" \
    --network none --read-only --cap-drop ALL --security-opt no-new-privileges \
    --pids-limit 32 --memory 64m "$tag" /fixture signal)"
  if [[ ! "$cid" =~ ^[a-f0-9]{64}$ ]]; then echo "Docker returned an invalid container ID." >&2; return 1; fi
  printf '%s\n' "$cid" > "$state/container-id"
  sudo docker start "$cid" >/dev/null
  running=0
  for ((i = 0; i < 50; i++)); do
    if ! logs="$(sudo docker logs "$cid" 2>&1)"; then
      printf 'Cannot read controlled container logs: %s\n' "$logs" >&2
      return 1
    fi
    if grep -Fxq 'WORKLOAD phase=ready pid=1' <<< "$logs"; then
      running=1
      break
    fi
    sleep 0.1
  done
  if (( ! running )); then echo "The controlled container did not become ready." >&2; return 1; fi
  host_pid="$(sudo docker inspect --format '{{.State.Pid}}' "$cid")"
  if [[ ! "$host_pid" =~ ^[1-9][0-9]*$ ]]; then echo "Container has no valid host PID." >&2; return 1; fi
  cgroup="$(cgroup_for_pid "$host_pid")"
  jq -n --argjson tgid "$host_pid" --arg cgroup "$cgroup" --arg cid "$cid" \
    '{tgid:$tgid,cgroup_id:$cgroup,container_id:$cid}' > "$work/evidence/container-meta.json"
  sudo "$work/agent" "$work/agent.bpf.o" "$host_pid" "$cgroup" 8 \
    > "$work/evidence/container-events.jsonl" 2> "$work/evidence/container-agent.err" &
  collector=$!
  if ! wait_for_agent "$work/evidence/container-events.jsonl" "$collector"; then
    cat "$work/evidence/container-agent.err" >&2
    return 1
  fi
  sudo docker kill --signal USR1 "$cid" >/dev/null
  exit_code="$(sudo docker wait "$cid")"
  sudo docker logs "$cid" > "$work/evidence/container-workload.log" 2>&1
  if [[ "$exit_code" != 0 ]]; then echo "Controlled container exited with $exit_code." >&2; return 1; fi
  if ! wait "$collector"; then
    collector=""
    cat "$work/evidence/container-agent.err" >&2
    return 1
  fi
  collector=""
  echo "Container event and scope recorded; run cleanup when finished."
}

cleanup() {
  local cid image_id actual running
  if [[ -L "$state" ]]; then echo "Refusing to follow a symbolic-link state directory." >&2; return 1; fi
  if [[ ! -d "$state" ]]; then echo "No Lab 12.1 container state exists."; return 0; fi
  read_state
  for file in image-id container-id rootfs.tar; do
    if [[ -L "$state/$file" ]]; then echo "Unexpected symbolic-link state file: $file" >&2; return 1; fi
  done
  sudo docker info --format '{{.ServerVersion}}' >/dev/null
  cid="$(sudo docker container ls -aq --no-trunc --filter "name=^/${name}$")"
  if [[ -n "$cid" ]]; then
    if [[ ! "$cid" =~ ^[a-f0-9]{64}$ ]]; then echo "Ambiguous container identity." >&2; return 1; fi
    if [[ -f "$state/container-id" ]] && [[ "$(cat "$state/container-id")" != "$cid" ]]; then
      echo "Container ID differs from the ownership record." >&2
      return 1
    fi
    actual="$(sudo docker inspect --format '{{index .Config.Labels "org.shikumi.ebpf-lab"}}' "$cid")"
    if [[ "$actual" != "$token" ]]; then echo "Container ownership label does not match." >&2; return 1; fi
    running="$(sudo docker inspect --format '{{.State.Running}}' "$cid")"
    if [[ "$running" == true ]]; then sudo docker stop --time 2 "$cid" >/dev/null; fi
    sudo docker rm "$cid" >/dev/null
    echo "Removed the owned container."
  else
    echo "Owned container is already absent."
  fi
  image_id="$(sudo docker image ls -q --no-trunc --filter "reference=$tag")"
  if [[ -n "$image_id" ]]; then
    if [[ ! "$image_id" =~ ^sha256:[a-f0-9]{64}$ ]]; then echo "Ambiguous image identity." >&2; return 1; fi
    if [[ -f "$state/image-id" ]] && [[ "$(cat "$state/image-id")" != "$image_id" ]]; then
      echo "Image ID differs from the ownership record." >&2
      return 1
    fi
    actual="$(sudo docker image inspect --format '{{index .Config.Labels "org.shikumi.ebpf-lab"}}' "$tag")"
    if [[ "$actual" != "$token" ]]; then echo "Image ownership label does not match." >&2; return 1; fi
    sudo docker image rm "$tag" >/dev/null
    echo "Removed the owned image tag."
  else
    echo "Owned image tag is already absent."
  fi
  for file in token name tag image-id container-id rootfs.tar; do
    if [[ -L "$state/$file" ]]; then echo "Unexpected symbolic-link state file: $file" >&2; return 1; fi
    if [[ -f "$state/$file" ]]; then rm -- "$state/$file"; fi
  done
  rmdir -- "$state"
}

trap finish EXIT
case "${1:-}" in
  run) [[ $# -eq 1 ]] || exit 2; run ;;
  cleanup) [[ $# -eq 1 ]] || exit 2; cleanup ;;
  *) echo "Usage: bash container.sh run | cleanup" >&2; exit 2 ;;
esac
