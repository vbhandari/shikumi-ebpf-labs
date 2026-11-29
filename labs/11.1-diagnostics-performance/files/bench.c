#define _GNU_SOURCE
#include <errno.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/syscall.h>
#include <time.h>
#include <unistd.h>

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
    unsigned long calls, delay_seconds;
    struct timespec delay, start, end;
    int64_t elapsed;

    if (argc != 3 || number(argv[1], 1000000, &calls) || !calls ||
        number(argv[2], 60, &delay_seconds)) {
        fprintf(stderr, "Usage: %s calls(1-1000000) start-delay-seconds(0-60)\n", argv[0]);
        return EXIT_FAILURE;
    }
    delay.tv_sec = (time_t)delay_seconds;
    delay.tv_nsec = 0;
    while (nanosleep(&delay, &delay)) {
        if (errno != EINTR) {
            perror("nanosleep");
            return EXIT_FAILURE;
        }
    }
    if (clock_gettime(CLOCK_MONOTONIC, &start)) {
        perror("clock_gettime start");
        return EXIT_FAILURE;
    }
    for (unsigned long i = 0; i < calls; i++) {
        if (syscall(SYS_getpid) < 0) {
            perror("getpid syscall");
            return EXIT_FAILURE;
        }
    }
    if (clock_gettime(CLOCK_MONOTONIC, &end)) {
        perror("clock_gettime end");
        return EXIT_FAILURE;
    }
    elapsed = (int64_t)(end.tv_sec - start.tv_sec) * 1000000000 +
              (int64_t)end.tv_nsec - (int64_t)start.tv_nsec;
    if (elapsed <= 0) {
        fprintf(stderr, "Invalid benchmark duration.\n");
        return EXIT_FAILURE;
    }
    printf("BENCH calls=%lu elapsed_ns=%lld\n", calls, (long long)elapsed);
    return EXIT_SUCCESS;
}
