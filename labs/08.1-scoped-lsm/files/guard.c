#include <errno.h>
#include <limits.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <sys/sysmacros.h>
#include <time.h>

#include <linux/types.h>
#include <bpf/bpf.h>
#include <bpf/libbpf.h>
#include "policy.h"

static volatile sig_atomic_t stopping;

static void stop(int signo)
{
    (void)signo;
    stopping = 1;
}

static int number(const char *text, unsigned long max, unsigned long *result)
{
    char *end;
    unsigned long value;
    errno = 0;
    value = strtoul(text, &end, 10);
    if (errno || *text == '\0' || *end != '\0' || !value || value > max)
        return -1;
    *result = value;
    return 0;
}

int main(int argc, char **argv)
{
    struct bpf_object *obj = NULL;
    struct bpf_program *program;
    struct bpf_link *link = NULL;
    struct timespec now, delay = { .tv_sec = 0, .tv_nsec = 100000000 };
    struct stat file;
    struct open_rule rule;
    unsigned long pid, duration;
    __u32 key = 0;
    __u64 denied = 0, read_errors = 0;
    int rules_fd, stats_fd, err, result = EXIT_FAILURE;
    time_t deadline;

    if (argc != 5 || number(argv[2], UINT_MAX, &pid) ||
        number(argv[4], 300, &duration)) {
        fprintf(stderr, "Usage: %s program.bpf.o target-pid fixture seconds\n", argv[0]);
        return EXIT_FAILURE;
    }
    if (lstat(argv[3], &file)) {
        perror("lstat fixture");
        return EXIT_FAILURE;
    }
    if (!S_ISREG(file.st_mode) || major(file.st_dev) > 4095 ||
        minor(file.st_dev) > 1048575) {
        fprintf(stderr, "Fixture must be a regular file with a representable device number.\n");
        return EXIT_FAILURE;
    }
    rule.tgid = (__u32)pid;
    rule.device = (major(file.st_dev) << 20) | minor(file.st_dev);
    rule.inode = (__u64)file.st_ino;
    setvbuf(stdout, NULL, _IOLBF, 0);
    signal(SIGINT, stop);
    signal(SIGTERM, stop);
    obj = bpf_object__open_file(argv[1], NULL);
    if (!obj) {
        fprintf(stderr, "Cannot open BPF object: %s\n", strerror(errno));
        goto out;
    }
    err = bpf_object__load(obj);
    if (err) {
        fprintf(stderr, "Cannot load BPF LSM program: %s\n", strerror(-err));
        goto out;
    }
    rules_fd = bpf_object__find_map_fd_by_name(obj, "rules");
    stats_fd = bpf_object__find_map_fd_by_name(obj, "stats");
    program = bpf_object__find_program_by_name(obj, "guard_open");
    if (rules_fd < 0 || stats_fd < 0 || !program) {
        fprintf(stderr, "The object lacks the expected maps or program.\n");
        goto out;
    }
    if (bpf_map_update_elem(rules_fd, &key, &rule, BPF_ANY)) {
        perror("Setting scoped rule");
        goto out;
    }
    link = bpf_program__attach_lsm(program);
    if (!link) {
        fprintf(stderr, "Cannot attach BPF LSM: %s\n", strerror(errno));
        goto out;
    }
    if (clock_gettime(CLOCK_MONOTONIC, &now)) {
        perror("clock_gettime");
        goto out;
    }
    deadline = now.tv_sec + (time_t)duration;
    printf("READY target=%u inode=%llu\n", rule.tgid, (unsigned long long)rule.inode);
    while (!stopping) {
        if (nanosleep(&delay, NULL) && errno != EINTR) {
            perror("nanosleep");
            goto out;
        }
        if (clock_gettime(CLOCK_MONOTONIC, &now)) {
            perror("clock_gettime");
            goto out;
        }
        if (now.tv_sec >= deadline)
            break;
    }
    bpf_link__destroy(link);
    link = NULL;
    if (bpf_map_lookup_elem(stats_fd, &key, &denied)) {
        perror("Reading denial count");
        goto out;
    }
    key = 1;
    if (bpf_map_lookup_elem(stats_fd, &key, &read_errors)) {
        perror("Reading kernel-field error count");
        goto out;
    }
    printf("STATS denied=%llu read_errors=%llu\n",
           (unsigned long long)denied, (unsigned long long)read_errors);
    if (read_errors) {
        fprintf(stderr, "Kernel field reads failed; the target was denied conservatively.\n");
        goto out;
    }
    result = EXIT_SUCCESS;
out:
    bpf_link__destroy(link);
    bpf_object__close(obj);
    return result;
}
