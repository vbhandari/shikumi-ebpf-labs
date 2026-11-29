#ifndef SHIKUMI_CORE_EVENT_H
#define SHIKUMI_CORE_EVENT_H

struct exec_event {
    __u32 tgid;
    char comm[16];
};

#endif
