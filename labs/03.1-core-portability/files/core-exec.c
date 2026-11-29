#include <errno.h>
#include <limits.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#include <linux/types.h>
#include <bpf/bpf.h>
#include <bpf/libbpf.h>
#include "event.h"

static volatile sig_atomic_t stopping;
static unsigned long events_seen;

static void stop(int signo)
{
    (void)signo;
    stopping = 1;
}

static int event_received(void *ctx, void *data, size_t size)
{
    const struct exec_event *event = data;
    (void)ctx;
    if (size != sizeof(*event)) {
        fprintf(stderr, "Unexpected event size: %zu\n", size);
        return -EINVAL;
    }
    printf("EVENT tgid=%u comm=%.16s\n", event->tgid, event->comm);
    events_seen++;
    return 0;
}

static int number(const char *text, unsigned long max, unsigned long *result)
{
    char *end;
    unsigned long value;
    errno = 0;
    value = strtoul(text, &end, 10);
    if (errno || *text == '\0' || *end != '\0' || value == 0 || value > max)
        return -1;
    *result = value;
    return 0;
}

int main(int argc, char **argv)
{
    struct bpf_object *obj = NULL;
    struct bpf_program *program;
    struct bpf_link *link = NULL;
    struct ring_buffer *ring = NULL;
    struct timespec now;
    unsigned long pid, duration;
    __u32 key = 0, selected;
    int target_fd, events_fd, err, result = EXIT_FAILURE;
    time_t deadline;

    if (argc != 4 || number(argv[2], UINT_MAX, &pid) ||
        number(argv[3], 300, &duration)) {
        fprintf(stderr, "Usage: %s program.bpf.o target-pid seconds (1-300)\n", argv[0]);
        return EXIT_FAILURE;
    }
    selected = (__u32)pid;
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
        fprintf(stderr, "Cannot load BPF object: %s\n", strerror(-err));
        goto out;
    }
    target_fd = bpf_object__find_map_fd_by_name(obj, "target");
    events_fd = bpf_object__find_map_fd_by_name(obj, "events");
    program = bpf_object__find_program_by_name(obj, "on_exec");
    if (target_fd < 0 || events_fd < 0 || !program) {
        fprintf(stderr, "The object lacks the expected maps or program.\n");
        goto out;
    }
    if (bpf_map_update_elem(target_fd, &key, &selected, BPF_ANY)) {
        perror("Setting target PID");
        goto out;
    }
    ring = ring_buffer__new(events_fd, event_received, NULL, NULL);
    if (!ring) {
        fprintf(stderr, "Cannot open ring buffer: %s\n", strerror(errno));
        goto out;
    }
    link = bpf_program__attach(program);
    if (!link) {
        fprintf(stderr, "Cannot attach tracepoint: %s\n", strerror(errno));
        goto out;
    }
    if (clock_gettime(CLOCK_MONOTONIC, &now)) {
        perror("clock_gettime");
        goto out;
    }
    deadline = now.tv_sec + (time_t)duration;
    printf("READY target=%u\n", selected);
    while (!stopping) {
        err = ring_buffer__poll(ring, 250);
        if (err < 0 && err != -EINTR) {
            fprintf(stderr, "Ring-buffer poll failed: %s\n", strerror(-err));
            goto out;
        }
        if (clock_gettime(CLOCK_MONOTONIC, &now)) {
            perror("clock_gettime");
            goto out;
        }
        if (now.tv_sec >= deadline)
            break;
    }
    printf("DONE events=%lu\n", events_seen);
    result = EXIT_SUCCESS;
out:
    bpf_link__destroy(link);
    ring_buffer__free(ring);
    bpf_object__close(obj);
    return result;
}
