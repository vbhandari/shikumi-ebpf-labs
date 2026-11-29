#include <errno.h>
#include <net/if.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#include <linux/types.h>
#include <bpf/bpf.h>
#include <bpf/libbpf.h>

static volatile sig_atomic_t stopping;

static void stop(int signo)
{
    (void)signo;
    stopping = 1;
}

int main(int argc, char **argv)
{
    struct bpf_object *obj = NULL;
    struct bpf_program *program, *selected = NULL;
    struct bpf_link *link = NULL;
    struct bpf_tcx_opts tcx_opts = { .sz = sizeof(tcx_opts) };
    struct timespec now, delay = { .tv_sec = 0, .tv_nsec = 100000000 };
    char *end;
    const char *name;
    unsigned long seconds;
    unsigned int ifindex;
    __u32 key = 0;
    __u64 drops = 0;
    int drops_fd, err, result = EXIT_FAILURE;
    time_t deadline;

    if (argc != 5 || (strcmp(argv[2], "xdp") && strcmp(argv[2], "tcx"))) {
        fprintf(stderr, "Usage: %s program.bpf.o xdp|tcx interface seconds\n", argv[0]);
        return EXIT_FAILURE;
    }
    errno = 0;
    seconds = strtoul(argv[4], &end, 10);
    if (errno || *argv[4] == '\0' || *end != '\0' || seconds == 0 || seconds > 300) {
        fprintf(stderr, "Duration must be between 1 and 300 seconds.\n");
        return EXIT_FAILURE;
    }
    ifindex = if_nametoindex(argv[3]);
    if (!ifindex) {
        fprintf(stderr, "Cannot find interface %s: %s\n", argv[3], strerror(errno));
        return EXIT_FAILURE;
    }
    name = !strcmp(argv[2], "xdp") ? "xdp_guard" : "tcx_guard";
    setvbuf(stdout, NULL, _IOLBF, 0);
    signal(SIGINT, stop);
    signal(SIGTERM, stop);
    obj = bpf_object__open_file(argv[1], NULL);
    if (!obj) {
        fprintf(stderr, "Cannot open BPF object: %s\n", strerror(errno));
        goto out;
    }
    bpf_object__for_each_program(program, obj) {
        int match = !strcmp(bpf_program__name(program), name);
        err = bpf_program__set_autoload(program, match);
        if (err) {
            fprintf(stderr, "Cannot select program: %s\n", strerror(-err));
            goto out;
        }
        if (match)
            selected = program;
    }
    if (!selected) {
        fprintf(stderr, "Expected program %s is missing.\n", name);
        goto out;
    }
    err = bpf_object__load(obj);
    if (err) {
        fprintf(stderr, "Cannot load %s program: %s\n", argv[2], strerror(-err));
        goto out;
    }
    drops_fd = bpf_object__find_map_fd_by_name(obj, "drops");
    if (drops_fd < 0) {
        fprintf(stderr, "Drop counter map is missing.\n");
        goto out;
    }
    if (!strcmp(argv[2], "xdp"))
        link = bpf_program__attach_xdp(selected, (int)ifindex);
    else
        link = bpf_program__attach_tcx(selected, (int)ifindex, &tcx_opts);
    if (!link) {
        fprintf(stderr, "Cannot attach %s on %s: %s\n", argv[2], argv[3], strerror(errno));
        goto out;
    }
    if (clock_gettime(CLOCK_MONOTONIC, &now)) {
        perror("clock_gettime");
        goto out;
    }
    deadline = now.tv_sec + (time_t)seconds;
    printf("READY mode=%s\n", argv[2]);
    while (!stopping) {
        struct timespec remaining = delay;
        if (nanosleep(&remaining, NULL) && errno != EINTR) {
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
    if (bpf_map_lookup_elem(drops_fd, &key, &drops)) {
        perror("Reading drop counter");
        goto out;
    }
    printf("DROPPED mode=%s count=%llu\n", argv[2], (unsigned long long)drops);
    result = EXIT_SUCCESS;
out:
    bpf_link__destroy(link);
    bpf_object__close(obj);
    return result;
}
