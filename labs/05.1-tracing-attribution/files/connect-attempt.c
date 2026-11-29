#include <arpa/inet.h>
#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/socket.h>
#include <unistd.h>

int main(void)
{
    struct sockaddr_in address = {
        .sin_family = AF_INET,
        .sin_port = 0,
        .sin_addr.s_addr = htonl(INADDR_LOOPBACK),
    };
    int fd = socket(AF_INET, SOCK_STREAM | SOCK_CLOEXEC, 0);
    int result, saved_errno;
    if (fd < 0) {
        perror("socket");
        return EXIT_FAILURE;
    }
    result = connect(fd, (struct sockaddr *)&address, sizeof(address));
    saved_errno = result < 0 ? errno : 0;
    printf("WORKLOAD_CONNECT ret=%d errno=%d\n", result, saved_errno);
    if (close(fd)) {
        perror("close");
        return EXIT_FAILURE;
    }
    if (result != -1 || saved_errno != ECONNREFUSED) {
        fprintf(stderr, "Expected a refused connection to loopback port 0.\n");
        return EXIT_FAILURE;
    }
    return EXIT_SUCCESS;
}
