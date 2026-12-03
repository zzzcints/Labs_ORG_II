.global _start

.section .text

/* Clock */
.equ CM_PER_GPIO1_CLKCTRL, 0x44e000AC

/* Watch Dog Timer */
.equ WDT_BASE, 0x44E35000
.equ WDT_WSPR, 0x48
.equ WDT_WWPS, 0x34

/* GPIO */
.equ GPIO1_OE, 0x134
.equ GPIO1_SETDATAOUT, 0x194
.equ GPIO1_CLEARDATAOUT, 0x190

.equ MASK_GPIO1_CLKCTRL, 0x00040002
.equ SOC_CM_PER_REGS,  0x44E00000
.equ CM_PER_GPIO1,     0xAC
.equ ADDR_CM_PER_GPIO1, (SOC_CM_PER_REGS + CM_PER_GPIO1)
.equ SOC_CONTROL_REGS, 0x44E10000

.equ CM_conf_gpmc_a5, SOC_CONTROL_REGS + 0x0854
.equ CM_conf_gpmc_a6, SOC_CONTROL_REGS + 0x0858
.equ CM_conf_gpmc_a7, SOC_CONTROL_REGS + 0x085C
.equ CM_conf_gpmc_a8, SOC_CONTROL_REGS + 0x0860

.equ SOC_GPIO_1_REGS, 0x4804C000

.equ PAD_GPIO, 0x7

/* LEDs USR0..USR3 = GPIO1_21..GPIO1_24 */
.equ LED_SHIFT, 21
.equ LED_MASK,  0x01E00000

.equ DELAY, 0x00600000

_start:
    /* Habilita o clock do GPIO1 */
    ldr r0, =ADDR_CM_PER_GPIO1
    ldr r1, =MASK_GPIO1_CLKCTRL
    ldr r2, [r0]
    orr r2, r2, r1
    str r2, [r0]

    /* Desabilita o watchdog */
    ldr r0, =WDT_BASE
    ldr r1, =0xAAAA
    str r1, [r0, #WDT_WSPR]
wdt_wait1:
    ldr r2, [r0, #WDT_WWPS]
    tst r2, #(1 << 4)
    bne wdt_wait1
    ldr r1, =0x5555
    str r1, [r0, #WDT_WSPR]
wdt_wait2:
    ldr r2, [r0, #WDT_WWPS]
    tst r2, #(1 << 4)
    bne wdt_wait2

    /* Pinmux: gpmc_a5..a8 em modo 7 (GPIO) */
    ldr r1, =PAD_GPIO
    ldr r0, =CM_conf_gpmc_a5
    str r1, [r0]
    ldr r0, =CM_conf_gpmc_a6
    str r1, [r0]
    ldr r0, =CM_conf_gpmc_a7
    str r1, [r0]
    ldr r0, =CM_conf_gpmc_a8
    str r1, [r0]

    /* Pinos dos LEDs como saida (OE = 0) */
    ldr r0, =SOC_GPIO_1_REGS
    ldr r5, =LED_MASK
    ldr r1, [r0, #GPIO1_OE]
    bic r1, r1, r5
    str r1, [r0, #GPIO1_OE]

    mov r4, #0                      /* contador 0..15 */

loop:
    /* Apaga os 4 LEDs e acende conforme o valor do contador */
    str r5, [r0, #GPIO1_CLEARDATAOUT]
    mov r1, r4, lsl #LED_SHIFT
    str r1, [r0, #GPIO1_SETDATAOUT]

    /* Delay */
    ldr r2, =DELAY
delay:
    subs r2, r2, #1
    bne delay

    /* Incrementa e volta a 0 depois do 15 */
    add r4, r4, #1
    and r4, r4, #0xF
    b loop