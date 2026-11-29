#include <linux/bpf.h>
#include <bpf/bpf_helpers.h>
#include "event.h"

struct {
    __uint(type, BPF_MAP_TYPE_ARRAY);
    __uint(max_entries, 1);
    __type(key, __u32);
    __type(value, struct agent_scope);
} scope SEC(".maps");

struct {
    __uint(type, BPF_MAP_TYPE_PERCPU_ARRAY);
    __uint(max_entries, 2);
    __type(key, __u32);
    __type(value, __u64);
} counters SEC(".maps");

struct {
    __uint(type, BPF_MAP_TYPE_RINGBUF);
    __uint(max_entries, 4096);
} events SEC(".maps");

static __always_inline void increment(__u32 key)
{
    __u64 *value = bpf_map_lookup_elem(&counters, &key);
    if (value)
        __sync_fetch_and_add(value, 1);
}

SEC("tracepoint/sched/sched_process_exec")
int on_exec(void *ctx)
{
    __u64 id = bpf_get_current_pid_tgid();
    __u64 cgroup = bpf_get_current_cgroup_id();
    __u32 key = 0;
    struct agent_scope *selected = bpf_map_lookup_elem(&scope, &key);
    struct agent_event *event;

    if (!selected || !selected->tgid || (id >> 32) != selected->tgid ||
        cgroup != selected->cgroup_id)
        return 0;
    increment(0);
    event = bpf_ringbuf_reserve(&events, sizeof(*event), 0);
    if (!event) {
        increment(1);
        return 0;
    }
    event->tgid = id >> 32;
    event->tid = (__u32)id;
    event->cgroup_id = cgroup;
    event->timestamp_ns = bpf_ktime_get_ns();
    bpf_get_current_comm(event->comm, sizeof(event->comm));
    bpf_ringbuf_submit(event, 0);
    return 0;
}

char LICENSE[] SEC("license") = "GPL";
