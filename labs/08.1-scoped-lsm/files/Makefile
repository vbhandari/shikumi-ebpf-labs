CC ?= cc
CLANG ?= clang
BPF_FLAGS := -O2 -g -target bpf -D__TARGET_ARCH_x86 -I.

.DELETE_ON_ERROR:

all: guard guard.bpf.o

vmlinux.h:
	bpftool btf dump file /sys/kernel/btf/vmlinux format c > $@.tmp
	mv $@.tmp $@

guard.bpf.o: guard.bpf.c policy.h vmlinux.h
	$(CLANG) $(BPF_FLAGS) -c $< -o $@

guard: guard.c policy.h
	$(CC) -O2 -Wall -Wextra -o $@ guard.c $$(pkg-config --cflags --libs libbpf)

clean:
	rm -f guard guard.bpf.o vmlinux.h vmlinux.h.tmp

.PHONY: all clean
