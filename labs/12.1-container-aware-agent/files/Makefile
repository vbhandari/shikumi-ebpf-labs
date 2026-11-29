CC ?= cc
CLANG ?= clang
ARCH_INCLUDE := /usr/include/$(shell uname -m)-linux-gnu
BPF_FLAGS := -O2 -g -target bpf -I$(ARCH_INCLUDE)

.DELETE_ON_ERROR:

all: fixture agent agent.bpf.o

fixture: fixture.c
	$(CC) -O2 -Wall -Wextra -static -o $@ $<

agent: agent.c event.h
	$(CC) -O2 -Wall -Wextra -o $@ agent.c $$(pkg-config --cflags --libs libbpf)

agent.bpf.o: agent.bpf.c event.h
	$(CLANG) $(BPF_FLAGS) -c $< -o $@

clean:
	rm -f fixture agent agent.bpf.o

.PHONY: all clean
