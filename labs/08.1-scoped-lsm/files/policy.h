#ifndef SHIKUMI_LSM_POLICY_H
#define SHIKUMI_LSM_POLICY_H

struct open_rule {
    __u32 tgid;
    __u32 device;
    __u64 inode;
};

#endif
