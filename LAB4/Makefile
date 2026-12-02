
CROSS_COMPILE ?= arm-linux-gnueabihf-

all2: startup.s
	$(CROSS_COMPILE)as startup.s -o startup.o
	$(CROSS_COMPILE)ld -o startup -T memmap startup.o
	$(CROSS_COMPILE)objcopy startup startup.bin -O binary
	$(CROSS_COMPILE)objdump -DSx -b binary -marm startup.bin > startup.lst

clean:
	rm -f *.o *.bin *.lst startup
