
CROSS_COMPILE ?= arm-linux-gnueabihf-

all2: startup.bin startup.lst

startup.o: startup.s uart.s util.s wdt.s
	$(CROSS_COMPILE)as startup.s uart.s util.s wdt.s -o startup.o

startup: startup.o memmap
	$(CROSS_COMPILE)ld -o startup -T memmap startup.o

startup.bin: startup
	$(CROSS_COMPILE)objcopy -O binary startup startup.bin

startup.lst: startup
	$(CROSS_COMPILE)objdump -D -S -x startup > startup.lst

clean:
	rm -f *.o *.bin *.lst startup

.PHONY: all2 clean
