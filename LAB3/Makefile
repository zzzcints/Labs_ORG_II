
CROSS_COMPILE ?= arm-linux-gnueabihf-

all: startup.s
	$(CROSS_COMPILE)as startup.s -o startup.o
	$(CROSS_COMPILE)ld -Ttext=0x82000000 -e _start startup.o -o startup.elf
	$(CROSS_COMPILE)objcopy -O binary startup.elf startup.bin
	$(CROSS_COMPILE)objdump -D startup.elf > startup.lst

clean:
	rm -f *.o *.elf *.bin *.lst
