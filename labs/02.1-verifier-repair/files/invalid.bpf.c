#include <linux/bpf.h>
#include <bpf/bpf_helpers.h>

SEC("tracepoint/sched/sched_process_exec")
int invalid_read(void *ctx)
{
    volatile int *unknown_address = (volatile int *)0x1234;
    return *unknown_address;
}

char LICENSE[] SEC("license") = "GPL";
