#include <linux/bpf.h>
#include <linux/if_ether.h>
#include <linux/in.h>
#include <linux/ip.h>
#include <bpf/bpf_endian.h>
#include <bpf/bpf_helpers.h>

struct {
    __uint(type, BPF_MAP_TYPE_ARRAY);
    __uint(max_entries, 1);
    __type(key, __u32);
    __type(value, __u64);
} drops SEC(".maps");

static __always_inline int is_icmp(void *data, void *end)
{
    struct ethhdr *eth = data;
    struct iphdr *ip;
    __u32 key = 0;
    __u64 *count;

    if ((void *)(eth + 1) > end || eth->h_proto != bpf_htons(ETH_P_IP))
        return 0;
    ip = (void *)(eth + 1);
    if ((void *)(ip + 1) > end || ip->protocol != IPPROTO_ICMP)
        return 0;
    count = bpf_map_lookup_elem(&drops, &key);
    if (count)
        __sync_fetch_and_add(count, 1);
    return 1;
}

SEC("xdp")
int xdp_guard(struct xdp_md *ctx)
{
    void *data = (void *)(long)ctx->data;
    void *end = (void *)(long)ctx->data_end;
    return is_icmp(data, end) ? XDP_DROP : XDP_PASS;
}

SEC("tcx/ingress")
int tcx_guard(struct __sk_buff *ctx)
{
    void *data = (void *)(long)ctx->data;
    void *end = (void *)(long)ctx->data_end;
    return is_icmp(data, end) ? TCX_DROP : TCX_PASS;
}

char LICENSE[] SEC("license") = "GPL";
