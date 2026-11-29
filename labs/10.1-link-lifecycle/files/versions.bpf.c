#include <linux/bpf.h>
#include <linux/if_ether.h>
#include <linux/in.h>
#include <linux/ip.h>
#include <bpf/bpf_endian.h>
#include <bpf/bpf_helpers.h>

SEC("tcx/ingress")
int allow_v1(struct __sk_buff *ctx)
{
    return TCX_PASS;
}

SEC("tcx/ingress")
int deny_v2(struct __sk_buff *ctx)
{
    void *data = (void *)(long)ctx->data;
    void *end = (void *)(long)ctx->data_end;
    struct ethhdr *eth = data;
    struct iphdr *ip;

    if ((void *)(eth + 1) > end || eth->h_proto != bpf_htons(ETH_P_IP))
        return TCX_PASS;
    ip = (void *)(eth + 1);
    if ((void *)(ip + 1) > end)
        return TCX_PASS;
    return ip->protocol == IPPROTO_ICMP ? TCX_DROP : TCX_PASS;
}

char LICENSE[] SEC("license") = "GPL";
