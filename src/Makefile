CC ?= $(CROSS)gcc
LD ?= $(CROSS)ld
OBJCOPY ?= $(CROSS)objcopy

PAYLOAD_CFLAGS := -O2 -fPIC -ffreestanding -fno-stack-protector \
	-fno-asynchronous-unwind-tables -fno-unwind-tables -nostdlib

all: compile

compile: uu-identity-payload.bin

head.o: payload_identity/head.S
	$(CC) $(PAYLOAD_CFLAGS) -c $< -o $@

payload.o: payload_identity/payload.c
	$(CC) $(PAYLOAD_CFLAGS) -c $< -o $@

payload.elf: head.o payload.o payload_identity/linker.ld
	$(LD) -T payload_identity/linker.ld --no-dynamic-linker -static -o $@ head.o payload.o

uu-identity-payload.bin: payload.elf
	$(OBJCOPY) -O binary $< $@

install: uu-identity-payload.bin
	install -d $(DESTDIR)/usr/libexec
	install -m 0644 uu-identity-payload.bin $(DESTDIR)/usr/libexec/uu-identity-payload.bin

clean:
	rm -f head.o payload.o payload.elf uu-identity-payload.bin

.PHONY: all compile install clean
