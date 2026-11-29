#define _GNU_SOURCE
#include <errno.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/syscall.h>
#include <time.h>
#include <unistd.h>

struct worker {
    unsigned long calls;
    unsigned long delay_us;
    int failed;
};

static int pause_for(unsigned long usec)
{
    struct timespec delay = { .tv_sec = (time_t)(usec / 1000000),
                              .tv_nsec = (long)(usec % 1000000) * 1000 };
    while (nanosleep(&delay, &delay)) {
        if (errno != EINTR)
            return -1;
    }
    return 0;
}

static void *run_worker(void *arg)
{
    struct worker *worker = arg;
    for (unsigned long i = 0; i < worker->calls; i++) {
        if (syscall(SYS_getpid) < 0 ||
            (worker->delay_us && pause_for(worker->delay_us))) {
            worker->failed = 1;
            break;
        }
    }
    return NULL;
}

static int number(const char *text, unsigned long max, unsigned long *result)
{
    char *end;
    unsigned long value;
    errno = 0;
    value = strtoul(text, &end, 10);
    if (errno || *text == '\0' || *end != '\0' || value > max)
        return -1;
    *result = value;
    return 0;
}

int main(int argc, char **argv)
{
    pthread_t threads[16];
    struct worker workers[16] = {};
    unsigned long count, calls, delay_us, start_seconds, created = 0;
    int failed = 0, err;

    if (argc != 5 || number(argv[1], 16, &count) || !count ||
        number(argv[2], 100000, &calls) || !calls ||
        number(argv[3], 1000000, &delay_us) ||
        number(argv[4], 60, &start_seconds)) {
        fprintf(stderr, "Usage: %s threads(1-16) calls(1-100000) delay-us(0-1000000) start-delay-s(0-60)\n", argv[0]);
        return EXIT_FAILURE;
    }
    printf("WORKLOAD pid=%ld calls=%lu\n", (long)getpid(), count * calls);
    fflush(stdout);
    if (pause_for(start_seconds * 1000000)) {
        perror("start delay");
        return EXIT_FAILURE;
    }
    for (unsigned long i = 0; i < count; i++) {
        workers[i].calls = calls;
        workers[i].delay_us = delay_us;
        err = pthread_create(&threads[i], NULL, run_worker, &workers[i]);
        if (err) {
            fprintf(stderr, "pthread_create: %s\n", strerror(err));
            failed = 1;
            break;
        }
        created++;
    }
    for (unsigned long i = 0; i < created; i++) {
        err = pthread_join(threads[i], NULL);
        if (err) {
            fprintf(stderr, "pthread_join: %s\n", strerror(err));
            failed = 1;
        } else if (workers[i].failed) {
            fprintf(stderr, "A workload syscall or delay failed.\n");
            failed = 1;
        }
    }
    return failed ? EXIT_FAILURE : EXIT_SUCCESS;
}
