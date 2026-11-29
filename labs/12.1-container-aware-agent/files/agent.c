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
static unsigned long long delivered;

static void stop(int signo)
{
    (void)signo;
    stopping = 1;
}

static int json_comm(const char comm[16])
{
    if (putchar('"') == EOF)
        return -1;
    for (size_t i = 0; i < 16 && comm[i]; i++) {
        unsigned char c = (unsigned char)comm[i];
        if (c == '"' || c == '\\') {
            if (printf("\\%c", c) < 0)
                return -1;
        } else if (c < 0x20 || c >= 0x7f) {
            if (printf("\\u%04x", c) < 0)
                return -1;
        } else if (putchar(c) == EOF) {
            return -1;
        }
    }
    return putchar('"') == EOF ? -1 : 0;
}

static int received(void *ctx, void *data, size_t size)
{
    const struct agent_scope *scope = ctx;
    const struct agent_event *event = data;
    if (size != sizeof(*event) || event->tgid != scope->tgid ||
        event->cgroup_id != scope->cgroup_id) {
        fprintf(stderr, "Invalid or out-of-scope event.\n");
        return -EINVAL;
    }
    if (printf("{\"type\":\"exec\",\"tgid\":%u,\"tid\":%u,"
               "\"cgroup_id\":\"%llu\",\"timestamp_ns\":\"%llu\",\"comm\":",
               event->tgid, event->tid, (unsigned long long)event->cgroup_id,
               (unsigned long long)event->timestamp_ns) < 0 ||
        json_comm(event->comm) || puts("}") == EOF) {
        fprintf(stderr, "Could not write an event.\n");
        return -EIO;
    }
    delivered++;
    return 0;
}

static int number(const char *text, unsigned long long max, unsigned long long *result)
{
    char *end;
    unsigned long long value;
    errno = 0;
    value = strtoull(text, &end, 10);
    if (errno || *text == '\0' || *text == '-' || *end != '\0' || !value || value > max)
        return -1;
    *result = value;
    return 0;
}

static int read_total(int fd, __u32 key, unsigned long long *total)
{
    int cpus = libbpf_num_possible_cpus();
    __u64 *values;
    if (cpus <= 0) {
        fprintf(stderr, "Cannot determine the number of possible CPUs.\n");
        return -1;
    }
    values = calloc((size_t)cpus, sizeof(*values));
    if (!values) {
        perror("calloc");
        return -1;
    }
    if (bpf_map_lookup_elem(fd, &key, values)) {
        perror("Reading per-CPU counter");
        free(values);
        return -1;
    }
    *total = 0;
    for (int i = 0; i < cpus; i++)
        *total += values[i];
    free(values);
    return 0;
}

int main(int argc, char **argv)
{
    struct bpf_object *obj = NULL;
    struct bpf_program *program;
    struct bpf_link *link = NULL;
    struct ring_buffer *ring = NULL;
    struct agent_scope selected = {};
    struct timespec now;
    unsigned long long pid, cgroup, duration, attempted, lost;
    __u32 key = 0;
    int scope_fd, events_fd, counters_fd, err, result = EXIT_FAILURE;
    time_t deadline;

    if (argc != 5 || number(argv[2], UINT_MAX, &pid) ||
        number(argv[3], ULLONG_MAX, &cgroup) || number(argv[4], 300, &duration)) {
        fprintf(stderr, "Usage: %s program.bpf.o host-pid cgroup-id seconds(1-300)\n", argv[0]);
        return EXIT_FAILURE;
    }
    selected.tgid = (__u32)pid;
    selected.cgroup_id = (__u64)cgroup;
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
    scope_fd = bpf_object__find_map_fd_by_name(obj, "scope");
    events_fd = bpf_object__find_map_fd_by_name(obj, "events");
    counters_fd = bpf_object__find_map_fd_by_name(obj, "counters");
    program = bpf_object__find_program_by_name(obj, "on_exec");
    if (scope_fd < 0 || events_fd < 0 || counters_fd < 0 || !program) {
        fprintf(stderr, "The object lacks the expected maps or program.\n");
        goto out;
    }
    if (bpf_map_update_elem(scope_fd, &key, &selected, BPF_ANY)) {
        perror("Setting agent scope");
        goto out;
    }
    ring = ring_buffer__new(events_fd, received, &selected, NULL);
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
    if (printf("{\"type\":\"ready\",\"target\":%u,\"cgroup_id\":\"%llu\"}\n",
               selected.tgid, (unsigned long long)selected.cgroup_id) < 0) {
        perror("Writing readiness");
        goto out;
    }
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
    bpf_link__destroy(link);
    link = NULL;
    do {
        err = ring_buffer__consume(ring);
        if (err < 0) {
            fprintf(stderr, "Ring-buffer drain failed: %s\n", strerror(-err));
            goto out;
        }
    } while (err > 0);
    if (read_total(counters_fd, 0, &attempted) || read_total(counters_fd, 1, &lost))
        goto out;
    if (printf("{\"type\":\"summary\",\"attempted\":%llu,\"delivered\":%llu,\"lost\":%llu}\n",
               attempted, delivered, lost) < 0) {
        perror("Writing summary");
        goto out;
    }
    if (!attempted || lost || attempted != delivered + lost) {
        fprintf(stderr, "No events, loss, or inconsistent event accounting.\n");
        goto out;
    }
    result = EXIT_SUCCESS;
out:
    bpf_link__destroy(link);
    ring_buffer__free(ring);
    bpf_object__close(obj);
    return result;
}
