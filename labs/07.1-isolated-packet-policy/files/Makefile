CC ?= cc
CLANG ?= clang
ARCH_INCLUDE := /usr/include/$(shell uname -m)-linux-gnu
BPF_FLAGS := -O2 -g -target bpf -I$(ARCH_INCLUDE)

.DELETE_ON_ERROR:

all: policy policy.bpf.o

policy: policy.c
	$(CC) -O2 -Wall -Wextra -o $@ $< $$(pkg-config --cflags --libs libbpf)

policy.bpf.o: policy.bpf.c
	$(CLANG) $(BPF_FLAGS) -c $< -o $@

clean:
	rm -f policy policy.bpf.o

.PHONY: all clean
