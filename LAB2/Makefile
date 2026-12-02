CROSS_COMPILE ?= arm-linux-gnueabihf-

all: test.s
	$(CROSS_COMPILE)as test.s -o test.o
	$(CROSS_COMPILE)objcopy test.o test.bin -O binary
	$(CROSS_COMPILE)objdump -D -b binary -marm test.bin > test.lst
	cp *.bin /$(HOME)/srv/tftp


clean:
	rm *.o *.bin *.lst

