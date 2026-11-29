#include "vmlinux.h"
#include <bpf/bpf_core_read.h>
#include <bpf/bpf_helpers.h>
#include <bpf/bpf_tracing.h>
#include "policy.h"

struct {
    __uint(type, BPF_MAP_TYPE_ARRAY);
    __uint(max_entries, 1);
    __type(key, __u32);
    __type(value, struct open_rule);
} rules SEC(".maps");

struct {
    __uint(type, BPF_MAP_TYPE_ARRAY);
    __uint(max_entries, 2);
    __type(key, __u32);
    __type(value, __u64);
} stats SEC(".maps");

static __always_inline void increment(__u32 key)
{
    __u64 *value = bpf_map_lookup_elem(&stats, &key);
    if (value)
        __sync_fetch_and_add(value, 1);
}

SEC("lsm/file_open")
int BPF_PROG(guard_open, struct file *file, int ret)
{
    struct inode *inode = NULL;
    struct open_rule *rule;
    __u64 ino = 0;
    __u32 key = 0, device = 0;

    if (ret)
        return ret;
    rule = bpf_map_lookup_elem(&rules, &key);
    if (!rule || !rule->tgid || (bpf_get_current_pid_tgid() >> 32) != rule->tgid)
        return 0;
    if (BPF_CORE_READ_INTO(&inode, file, f_inode) || !inode ||
        BPF_CORE_READ_INTO(&ino, inode, i_ino) ||
        BPF_CORE_READ_INTO(&device, inode, i_sb, s_dev)) {
        increment(1);
        return -1;
    }
    if (ino == rule->inode && device == rule->device) {
        increment(0);
        return -1;
    }
    return 0;
}

char LICENSE[] SEC("license") = "GPL";
