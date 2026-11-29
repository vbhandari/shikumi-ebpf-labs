CC ?= cc
CLANG ?= clang
ARCH_INCLUDE := /usr/include/$(shell uname -m)-linux-gnu
BPF_FLAGS := -O2 -g -target bpf -I$(ARCH_INCLUDE)

.DELETE_ON_ERROR:

all: workload metrics metrics.bpf.o

workload: workload.c
	$(CC) -O2 -Wall -Wextra -pthread -o $@ $<

metrics: metrics.c event.h
	$(CC) -O2 -Wall -Wextra -o $@ metrics.c $$(pkg-config --cflags --libs libbpf)

metrics.bpf.o: metrics.bpf.c event.h
	$(CLANG) $(BPF_FLAGS) -c $< -o $@

clean:
	rm -f workload metrics metrics.bpf.o

.PHONY: all clean
