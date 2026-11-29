#ifndef SHIKUMI_AGENT_EVENT_H
#define SHIKUMI_AGENT_EVENT_H

struct agent_scope {
    __u32 tgid;
    __u32 reserved;
    __u64 cgroup_id;
};

struct agent_event {
    __u32 tgid;
    __u32 tid;
    __u64 cgroup_id;
    __u64 timestamp_ns;
    char comm[16];
};

#endif
