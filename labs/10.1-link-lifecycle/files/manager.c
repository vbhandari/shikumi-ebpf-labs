#include <errno.h>
#include <net/if.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

#include <linux/bpf.h>
#include <bpf/bpf.h>
#include <bpf/libbpf.h>

static int show_link(const char *path)
{
    struct bpf_link_info info = {};
    __u32 size = sizeof(info);
    int fd = bpf_obj_get(path);
    if (fd < 0) {
        perror("Opening pinned link");
        return EXIT_FAILURE;
    }
    if (bpf_obj_get_info_by_fd(fd, &info, &size)) {
        perror("Reading pinned link information");
        close(fd);
        return EXIT_FAILURE;
    }
    if (info.type != BPF_LINK_TYPE_TCX) {
        fprintf(stderr, "Pinned object is not a TCX link.\n");
        close(fd);
        return EXIT_FAILURE;
    }
    printf("{\"id\":%u,\"prog_id\":%u,\"ifindex\":%u}\n",
           info.id, info.prog_id, info.tcx.ifindex);
    if (close(fd)) {
        perror("Closing pinned link");
        return EXIT_FAILURE;
    }
    return EXIT_SUCCESS;
}

int main(int argc, char **argv)
{
    struct bpf_object *obj = NULL;
    struct bpf_program *program, *selected = NULL;
    struct bpf_link *link = NULL;
    struct bpf_tcx_opts opts = { .sz = sizeof(opts) };
    const char *action, *path, *mode, *program_name;
    unsigned int ifindex = 0;
    int err, result = EXIT_FAILURE;

    if (argc == 3 && !strcmp(argv[1], "show"))
        return show_link(argv[2]);
    if ((argc != 6 || strcmp(argv[1], "attach")) &&
        (argc != 5 || strcmp(argv[1], "update"))) {
        fprintf(stderr, "Usage: %s attach object interface pin pass|drop\n"
                        "       %s update object pin pass|drop\n"
                        "       %s show pin\n", argv[0], argv[0], argv[0]);
        return EXIT_FAILURE;
    }
    action = argv[1];
    path = !strcmp(action, "attach") ? argv[4] : argv[3];
    mode = !strcmp(action, "attach") ? argv[5] : argv[4];
    if (strcmp(mode, "pass") && strcmp(mode, "drop")) {
        fprintf(stderr, "Mode must be pass or drop.\n");
        return EXIT_FAILURE;
    }
    if (!strcmp(action, "attach")) {
        ifindex = if_nametoindex(argv[3]);
        if (!ifindex) {
            fprintf(stderr, "Cannot find interface %s: %s\n", argv[3], strerror(errno));
            return EXIT_FAILURE;
        }
    }
    program_name = !strcmp(mode, "pass") ? "allow_v1" : "deny_v2";
    obj = bpf_object__open_file(argv[2], NULL);
    if (!obj) {
        fprintf(stderr, "Cannot open BPF object: %s\n", strerror(errno));
        goto out;
    }
    bpf_object__for_each_program(program, obj) {
        int match = !strcmp(bpf_program__name(program), program_name);
        err = bpf_program__set_autoload(program, match);
        if (err) {
            fprintf(stderr, "Cannot select program: %s\n", strerror(-err));
            goto out;
        }
        if (match)
            selected = program;
    }
    if (!selected) {
        fprintf(stderr, "Expected program %s is missing.\n", program_name);
        goto out;
    }
    err = bpf_object__load(obj);
    if (err) {
        fprintf(stderr, "Cannot load program: %s\n", strerror(-err));
        goto out;
    }
    if (!strcmp(action, "attach")) {
        link = bpf_program__attach_tcx(selected, (int)ifindex, &opts);
        if (!link) {
            fprintf(stderr, "Cannot attach TCX link: %s\n", strerror(errno));
            goto out;
        }
        err = bpf_link__pin(link, path);
        if (err) {
            fprintf(stderr, "Cannot pin link: %s\n", strerror(-err));
            goto out;
        }
    } else {
        link = bpf_link__open(path);
        if (!link) {
            fprintf(stderr, "Cannot open pinned link: %s\n", strerror(errno));
            goto out;
        }
        err = bpf_link__update_program(link, selected);
        if (err) {
            fprintf(stderr, "Cannot update pinned link: %s\n", strerror(-err));
            goto out;
        }
    }
    printf("LINK action=%s mode=%s\n", action, mode);
    result = EXIT_SUCCESS;
out:
    bpf_link__destroy(link);
    bpf_object__close(obj);
    return result;
}
