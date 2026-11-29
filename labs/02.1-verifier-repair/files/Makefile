CC ?= cc
CLANG ?= clang
ARCH_INCLUDE := /usr/include/$(shell uname -m)-linux-gnu
BPF_FLAGS := -O2 -g -target bpf -I$(ARCH_INCLUDE)

.DELETE_ON_ERROR:

all: load-bpf invalid.bpf.o fixed.bpf.o

load-bpf: load-bpf.c
	$(CC) -O2 -Wall -Wextra -o $@ $< $$(pkg-config --cflags --libs libbpf)

%.bpf.o: %.bpf.c
	$(CLANG) $(BPF_FLAGS) -c $< -o $@

clean:
	rm -f load-bpf invalid.bpf.o fixed.bpf.o

.PHONY: all clean
