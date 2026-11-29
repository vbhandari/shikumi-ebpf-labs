#include <linux/bpf.h>
#include <bpf/bpf_helpers.h>

SEC("tracepoint/sched/sched_process_exec")
int repaired_read(void *ctx)
{
    /* Replace this untrusted pointer dereference with a safe return value. */
    volatile int *unknown_address = (volatile int *)0x1234;
    return *unknown_address;
}

char LICENSE[] SEC("license") = "GPL";
