# Lab 12.1: Build a container-aware observation agent

**Module M12 capstone - about 3 hours - [Lab index](../../README.md#lab-index)**

**Goal:** Combine process and cgroup attribution, bounded event transport,
loss accounting, a controlled container, and safe lifecycle cleanup.

## Before you start

Complete Labs 1-11. The host stage needs cgroup v2 and the exec tracepoint.
The container stage additionally needs a working Docker Engine, a writable
local image store, and permission to use `sudo docker`. Docker is optional
for earlier labs and is not installed by the course provisioner; install it
from Docker's official Ubuntu guide
(https://docs.docker.com/engine/install/ubuntu/) before Stage 3. Review the
scripts before running them on a dedicated VM.

The agent filters **both** one host TGID and one cgroup ID in the kernel.
It reports the cgroup ID and monotonic timestamp as strings in JSON, and
counts attempted, delivered, and lost events. It is an observation tool, not
an access-control policy or a production container identity service. For
non-ASCII process names, this sample escapes individual bytes as `\u00xx`;
do not interpret that representation as Unicode text.

## Stage 1: Build and inspect

```bash
bash ~/shikumi-ebpf-labs/labs/12.1-container-aware-agent/setup.sh
cd "${LAB_HOME:-$HOME/labs}/12.1"
make
sudo -v
```

Inspect `agent.bpf.c`, `agent.c`, and `event.h`. Identify the scope map,
per-CPU counters, ring-buffer reservation, record format, and shutdown drain.
The fixture is statically linked so its container needs no base image.

## Stage 2: Observe a host process

```bash
bash ~/shikumi-ebpf-labs/labs/12.1-container-aware-agent/host.sh
cat evidence/host-events.jsonl
```

The helper starts one controlled fixture, resolves its cgroup v2 inode,
attaches the agent, and triggers one exec through a private FIFO. Compare the
event's host TGID and cgroup ID with `evidence/host-meta.json`.

## Stage 3: Observe a container

```bash
sudo docker info
bash ~/shikumi-ebpf-labs/labs/12.1-container-aware-agent/container.sh run
cat evidence/container-events.jsonl
bash ~/shikumi-ebpf-labs/bin/shikumi-check lab 12.1
```

The helper imports a locally generated root filesystem containing only the
fixture; it pulls no image. It creates a uniquely named and labelled
container with no network, a read-only filesystem, no added capabilities,
and bounded memory and PIDs. After attaching, it signals **that container
only** to exec the fixture. The JSON reports its host TGID; the workload
reports PID 1 inside its PID namespace. Docker metadata associates the host
PID with this particular container, while the event carries the cgroup ID.

Existing evidence is not overwritten. If a stage fails, inspect its
`*-agent.err` and run the cleanup below before retrying.

## Stage 4: Evaluate and extend

Compare `attempted`, `delivered`, and `lost`; this controlled run requires
`1 = 1 + 0`. Describe how cgroup reuse, process exit, dropped events, and
container-runtime metadata races affect attribution. Design a bounded
metadata cache and a policy for unknown identities.

**Optional Kubernetes gate:** On a separately authorized cluster, design and
test pod metadata enrichment and RBAC. No Kubernetes cluster, kubeconfig
changes, deployment, or Kubernetes validation is included in the core VM
exercise; do not claim Kubernetes support based on the Docker result.

## Checks

Both host and container exec events match their recorded TGID and cgroup,
both account for one event without loss, and the container reports PID 1
while its host TGID is different.

## Cleanup

```bash
bash ~/shikumi-ebpf-labs/labs/12.1-container-aware-agent/cleanup.sh
bash ~/shikumi-ebpf-labs/labs/12.1-container-aware-agent/cleanup.sh
```

Cleanup verifies the lab's unique ownership labels, then removes only its
container and image tag. It does not prune images, containers, or build caches.
The BPF link and maps are unpinned and close on agent exit; evidence remains.

## Tested

Ubuntu 26.04.1 x86-64, kernel `7.0.0-42-generic`, clang 21.1.8 and libbpf
1.6.3, with cgroup v2 and Docker Engine. Host and isolated-container stages
each observed exactly one scoped event with no loss; cleanup removed only the
lab's container and image tag. Kubernetes remains unverified.
