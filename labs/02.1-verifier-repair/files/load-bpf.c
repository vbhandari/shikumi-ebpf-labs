#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include <bpf/libbpf.h>

int main(int argc, char **argv)
{
    const size_t log_size = 1024 * 1024;
    struct bpf_object_open_opts opts = {};
    struct bpf_object *obj;
    char *log;
    int err;

    if (argc != 2) {
        fprintf(stderr, "Usage: %s program.bpf.o\n", argv[0]);
        return EXIT_FAILURE;
    }

    log = calloc(1, log_size);
    if (!log) {
        perror("calloc");
        return EXIT_FAILURE;
    }
    opts.sz = sizeof(opts);
    opts.kernel_log_buf = log;
    opts.kernel_log_size = log_size;
    opts.kernel_log_level = 1;
    obj = bpf_object__open_file(argv[1], &opts);
    if (!obj) {
        fprintf(stderr, "Cannot open BPF object: %s\n", strerror(errno));
        free(log);
        return EXIT_FAILURE;
    }

    err = bpf_object__load(obj);
    if (err) {
        fprintf(stderr, "LOAD_ERROR=%d (%s)\n%s\n", -err, strerror(-err), log);
    } else {
        puts("LOAD_OK");
    }
    bpf_object__close(obj);
    free(log);
    return err ? EXIT_FAILURE : EXIT_SUCCESS;
}
