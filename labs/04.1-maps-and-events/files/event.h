#ifndef SHIKUMI_METRICS_EVENT_H
#define SHIKUMI_METRICS_EVENT_H

struct syscall_event {
    __u32 tgid;
    __u32 tid;
};

#endif
