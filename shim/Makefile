# Builds noshape.so, the LD_PRELOAD shim that fixes black boxes behind FL Studio's transparent windows on XWayland
# and keeps Wine off X shared memory (MIT-SHM) inside the sandbox.
CFLAGS ?= -O2 -Wall
PREFIX ?= $(HOME)/.local/lib/fl

noshape.so: noshape.c
	$(CC) $(CFLAGS) $(LDFLAGS) -shared -fPIC -o $@ $< -ldl

install: noshape.so
	install -Dm755 noshape.so $(PREFIX)/noshape.so

clean:
	rm -f noshape.so

.PHONY: install clean
