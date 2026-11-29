CC ?= cc
CLANG ?= clang
BPF_FLAGS := -O2 -g -target bpf -D__TARGET_ARCH_x86 -I.

.DELETE_ON_ERROR:

all: core-exec core-exec.bpf.o

vmlinux.h:
	bpftool btf dump file /sys/kernel/btf/vmlinux format c > $@.tmp
	mv $@.tmp $@

core-exec.bpf.o: core-exec.bpf.c event.h vmlinux.h
	$(CLANG) $(BPF_FLAGS) -c $< -o $@

core-exec: core-exec.c event.h
	$(CC) -O2 -Wall -Wextra -o $@ $< $$(pkg-config --cflags --libs libbpf)

clean:
	rm -f core-exec core-exec.bpf.o vmlinux.h vmlinux.h.tmp

.PHONY: all clean
