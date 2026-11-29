CC ?= cc
CLANG ?= clang
ARCH_INCLUDE := /usr/include/$(shell uname -m)-linux-gnu
BPF_FLAGS := -O2 -g -target bpf -I$(ARCH_INCLUDE)

.DELETE_ON_ERROR:

all: manager versions.bpf.o

manager: manager.c
	$(CC) -O2 -Wall -Wextra -o $@ $< $$(pkg-config --cflags --libs libbpf)

versions.bpf.o: versions.bpf.c
	$(CLANG) $(BPF_FLAGS) -c $< -o $@

clean:
	rm -f manager versions.bpf.o

.PHONY: all clean
