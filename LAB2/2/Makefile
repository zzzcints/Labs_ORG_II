CROSS_COMPILE ?= arm-linux-gnueabihf-

all: startup2.s
	$(CROSS_COMPILE)as startup2.s -o startup2.o
	$(CROSS_COMPILE)objcopy startup2.o startup2.bin -O binary
	$(CROSS_COMPILE)objdump -D -b binary -marm startup2.bin > startup2.lst
	cp *.bin /$(HOME)/srv/tftp


clean:
	rm *.o *.bin *.lst

