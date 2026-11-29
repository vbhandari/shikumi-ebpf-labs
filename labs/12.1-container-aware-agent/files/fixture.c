#include <errno.h>
#include <fcntl.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

static volatile sig_atomic_t started;
static volatile sig_atomic_t expired;

static void notify(int signo)
{
    if (signo == SIGUSR1)
        started = 1;
    else if (signo == SIGALRM)
        expired = 1;
}

static int wait_for_signal(void)
{
    struct sigaction action = { .sa_handler = notify };
    sigset_t blocked, previous;
    sigemptyset(&action.sa_mask);
    if (sigaction(SIGUSR1, &action, NULL) || sigaction(SIGALRM, &action, NULL)) {
        perror("sigaction");
        return -1;
    }
    sigemptyset(&blocked);
    sigaddset(&blocked, SIGUSR1);
    sigaddset(&blocked, SIGALRM);
    if (sigprocmask(SIG_BLOCK, &blocked, &previous)) {
        perror("sigprocmask");
        return -1;
    }
    alarm(60);
    printf("WORKLOAD phase=ready pid=%ld\n", (long)getpid());
    fflush(stdout);
    while (!started && !expired)
        sigsuspend(&previous);
    alarm(0);
    if (sigprocmask(SIG_SETMASK, &previous, NULL)) {
        perror("sigprocmask restore");
        return -1;
    }
    if (!started) {
        fprintf(stderr, "Timed out waiting for the controlled trigger.\n");
        return -1;
    }
    return 0;
}

static int wait_for_fifo(const char *path)
{
    char byte;
    int fd = open(path, O_RDONLY);
    ssize_t count;
    if (fd < 0) {
        perror("open trigger");
        return -1;
    }
    do {
        count = read(fd, &byte, 1);
    } while (count < 0 && errno == EINTR);
    if (close(fd)) {
        perror("close trigger");
        return -1;
    }
    if (count != 1 || byte != 'g') {
        fprintf(stderr, "Invalid trigger.\n");
        return -1;
    }
    return 0;
}

int main(int argc, char **argv)
{
    if (argc == 2 && !strcmp(argv[1], "observed")) {
        printf("WORKLOAD phase=observed pid=%ld\n", (long)getpid());
        return EXIT_SUCCESS;
    }
    if (argc == 3 && !strcmp(argv[1], "fifo")) {
        if (wait_for_fifo(argv[2]))
            return EXIT_FAILURE;
    } else if (argc == 2 && !strcmp(argv[1], "signal")) {
        if (wait_for_signal())
            return EXIT_FAILURE;
    } else {
        fprintf(stderr, "Usage: %s fifo path | signal | observed\n", argv[0]);
        return EXIT_FAILURE;
    }
    execl(argv[0], "fixture", "observed", NULL);
    perror("exec fixture");
    return EXIT_FAILURE;
}
