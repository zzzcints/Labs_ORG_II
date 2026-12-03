
/********************************************************
 * RELOGIO COMPLETO - BEAGLEBONE BLACK
 * Arquitetura: ARM Cortex-A8
 * Comunicacao: UART0
 * Relogio: RTC
 ********************************************************/

/* Clock */
.equ CM_PER_GPIO1_CLKCTRL, 0x44e000AC
.equ CM_RTC_RTC_CLKCTRL,   0x44E00800
.equ CM_RTC_CLKSTCTRL,     0x44E00804

/* Watchdog */
.equ WDT_BASE, 0x44E35000

/* GPIO */
.equ GPIO1_OE,             0x4804C134
.equ GPIO1_SETDATAOUT,     0x4804C194
.equ GPIO1_CLEARDATAOUT,   0x4804C190

/* RTC */
.equ RTC_BASE,             0x44E3E000
.equ RTC_SECONDS,          0x00
.equ RTC_MINUTES,          0x04
.equ RTC_HOURS,            0x08
.equ RTC_DAYS,             0x0C
.equ RTC_MONTHS,           0x10
.equ RTC_YEARS,            0x14
.equ RTC_CTRL,             0x40

/* UART */
.equ UART0_BASE,           0x44E09000

/* CPSR */
.equ CPSR_I,   0x80
.equ CPSR_F,   0x40
.equ CPSR_SVC, 0x13

/* Stack */
.equ STACK_TOP, 0x8001B400


/********************************************************
 * VECTOR TABLE
 ********************************************************/

_vector_table:
    ldr pc, _reset
    ldr pc, _undf
    ldr pc, _swi
    ldr pc, _pabt
    ldr pc, _dabt
    nop
    ldr pc, _irq
    ldr pc, _fiq

_reset: .word _start
_undf:  .word 0x4030CE24
_swi:   .word 0x4030CE28
_pabt:  .word 0x4030CE2C
_dabt:  .word 0x4030CE30
        nop
_irq:   .word 0x4030CE38
_fiq:   .word 0x4030CE3C


/********************************************************
 * STARTUP
 ********************************************************/

_start:

    /* Configura modo SVC */
    mrs r0, cpsr
    bic r0, r0, #0x1F
    orr r0, r0, #CPSR_SVC
    orr r0, r0, #(CPSR_I|CPSR_F)
    msr cpsr, r0

    /* Inicializa pilha */
    ldr sp, =STACK_TOP

    /* Inicializacao do hardware */
    bl .disable_wdt
    bl .gpio_setup
    bl .rtc_setup

    /* Mensagem inicial */
    ldr r0, =hello
    bl .print_string

    ldr r0, =instructions
    bl .print_string


/********************************************************
 * MAIN LOOP
 ********************************************************/

.main_loop:

    /* Verifica se usuario digitou alguma tecla */
    ldr r1, =UART0_BASE
    ldr r2, [r1, #0x14]
    tst r2, #1
    beq .show_clock

    bl .uart_getc

    /* Verifica A ou a */
    cmp r0, #'A'
    beq .adjust_clock

    cmp r0, #'a'
    beq .adjust_clock

.show_clock:

    /* LED */
    ldr r0, =GPIO1_CLEARDATAOUT
    ldr r1, =(1<<21)
    str r1, [r0]

    /* Imprime data */
    bl .print_date

    /* Imprime hora */
    bl .print_time

    ldr r0, =newline
    bl .print_string

    bl .delay

    ldr r0, =GPIO1_SETDATAOUT
    ldr r1, =(1<<21)
    str r1, [r0]

    bl .delay

    b .main_loop


/********************************************************
 * GPIO SETUP
 ********************************************************/

.gpio_setup:

    ldr r0, =CM_PER_GPIO1_CLKCTRL
    ldr r1, =0x40002
    str r1, [r0]

    ldr r0, =GPIO1_OE
    ldr r1, [r0]
    bic r1, r1, #(1<<21)
    str r1, [r0]

    bx lr


/********************************************************
 * RTC SETUP
 ********************************************************/

.rtc_setup:

    stmfd sp!, {r0-r1,lr}

    /* Habilita clock RTC */
    ldr r0, =CM_RTC_CLKSTCTRL
    mov r1, #0x2
    str r1, [r0]

    ldr r0, =CM_RTC_RTC_CLKCTRL
    str r1, [r0]

    /* Desbloqueia escrita */
    ldr r0, =RTC_BASE

    ldr r1, =0x83E70B13
    str r1, [r0, #0x6c]

    ldr r1, =0x95A4F1E0
    str r1, [r0, #0x70]

    /* Clock externo */
    ldr r1, =0x48
    str r1, [r0, #0x54]

    /* Habilita RTC */
    mov r1, #1
    str r1, [r0, #RTC_CTRL]

    ldmfd sp!, {r0-r1,pc}


/********************************************************
 * UART PUT CHARACTER
 ********************************************************/

.uart_putc:

    stmfd sp!, {r1-r2,lr}

    ldr r1, =UART0_BASE

.wait_tx:

    ldr r2, [r1, #0x14]
    tst r2, #(1<<5)
    beq .wait_tx

    strb r0, [r1]

    ldmfd sp!, {r1-r2,pc}


/********************************************************
 * UART GET CHARACTER
 ********************************************************/

.uart_getc:

    stmfd sp!, {r1-r2,lr}

    ldr r1, =UART0_BASE

.wait_rx:

    ldr r2, [r1, #0x14]
    tst r2, #1
    beq .wait_rx

    ldrb r0, [r1]

    ldmfd sp!, {r1-r2,pc}


/********************************************************
 * PRINT STRING
 * R0 = endereco da string
 ********************************************************/

.print_string:

    stmfd sp!, {r0-r2,lr}

    mov r1, r0

.print_loop:

    ldrb r0, [r1], #1

    cmp r0, #0
    beq .print_end

    bl .uart_putc

    b .print_loop

.print_end:

    ldmfd sp!, {r0-r2,pc}


/********************************************************
 * PRINT BCD
 * R0 = numero em BCD
 * Exemplo: 0x25 imprime 25
 ********************************************************/

.print_bcd:

    stmfd sp!, {r1-r2,lr}

    mov r2, r0

    /* Dezena */
    mov r0, r2, LSR #4
    and r0, r0, #0x0F
    add r0, r0, #0x30
    bl .uart_putc

    /* Unidade */
    and r0, r2, #0x0F
    add r0, r0, #0x30
    bl .uart_putc

    ldmfd sp!, {r1-r2,pc}


/********************************************************
 * PRINT DATE
 ********************************************************/

.print_date:

    stmfd sp!, {r4-r6,lr}

    ldr r0, =date_label
    bl .print_string

    ldr r1, =RTC_BASE

    /* Dia */
    ldr r0, [r1, #RTC_DAYS]
    bl .print_bcd

    ldr r0, =day_month_separator
    bl .print_string

    /* Mes */
    ldr r1, =RTC_BASE
    ldr r5, [r1, #RTC_MONTHS]

        /* BCD para decimal */
    and r4, r5, #0x0F
    mov r5, r5, LSR #4
    and r5, r5, #0x0F

    mov r6, #10
    mul r5, r6, r5
    add r5, r5, r4

    /* Verifica se o mes esta entre 1 e 12 */
    cmp r5, #1
    blt .invalid_month

    cmp r5, #12
    bgt .invalid_month

    /* Indice da tabela: mes - 1 */
    sub r5, r5, #1

    ldr r6, =month_table
    ldr r0, [r6, r5, LSL #2]
    bl .print_string

    b .print_year

.invalid_month:

    ldr r0, =invalid_month_text
    bl .print_string
        .asciz "Mes invalido"

.print_year:

    ldr r6, =month_table
    ldr r0, [r6, r5, LSL #2]
    bl .print_string

    ldr r0, =year_separator
    bl .print_string

    /* Ano: prefixo 20 */
    ldr r0, =century
    bl .print_string

    ldr r1, =RTC_BASE
    ldr r0, [r1, #RTC_YEARS]
    bl .print_bcd

    ldr r0, =newline
    bl .print_string

    ldmfd sp!, {r4-r6,pc}


/********************************************************
 * PRINT TIME
 ********************************************************/

.print_time:

    stmfd sp!, {r4,lr}

    ldr r0, =time_label
    bl .print_string

    ldr r1, =RTC_BASE

    /* Hora */
    ldr r0, [r1, #RTC_HOURS]
    bl .print_bcd

    ldr r0, =colon
    bl .uart_putc

    /* Minutos */
    ldr r1, =RTC_BASE
    ldr r0, [r1, #RTC_MINUTES]
    bl .print_bcd

    ldr r0, =colon
    bl .uart_putc

    /* Segundos */
    ldr r1, =RTC_BASE
    ldr r0, [r1, #RTC_SECONDS]
    bl .print_bcd

    ldr r0, =newline
    bl .print_string

    ldmfd sp!, {r4,pc}


/********************************************************
 * READ TWO DIGITS
 *
 * Recebe dois caracteres pela UART.
 * Exemplo: usuario digita 25
 * Retorno R0 = 0x25 (BCD)
 ********************************************************/

.read_bcd2:

    stmfd sp!, {r1-r3,lr}

    /* Primeiro digito */
    bl .uart_getc
    bl .uart_putc

    sub r3, r0, #0x30
    mov r3, r3, LSL #4

    /* Segundo digito */
    bl .uart_getc
    bl .uart_putc

    sub r0, r0, #0x30
    and r0, r0, #0x0F

    orr r0, r0, r3

    ldr r0, =newline
    bl .print_string

    ldmfd sp!, {r1-r3,pc}


/********************************************************
 * AJUSTE DO RELOGIO
 ********************************************************/

.adjust_clock:

    stmfd sp!, {r4-r9,lr}

    ldr r0, =adjust_title
    bl .print_string

    /* Dia */
    ldr r0, =prompt_day
    bl .print_string
    bl .read_bcd2
    mov r4, r0

    /* Mes */
    ldr r0, =prompt_month
    bl .print_string
    bl .read_bcd2
    mov r5, r0

    /* Ano */
    ldr r0, =prompt_year
    bl .print_string
    bl .read_bcd2
    mov r6, r0

    /* Hora */
    ldr r0, =prompt_hour
    bl .print_string
    bl .read_bcd2
    mov r7, r0

    /* Minutos */
    ldr r0, =prompt_minute
    bl .print_string
    bl .read_bcd2
    mov r8, r0

    /* Segundos */
    ldr r0, =prompt_second
    bl .print_string
    bl .read_bcd2
    mov r9, r0

    /* Para o RTC durante a escrita */
    ldr r0, =RTC_BASE
    mov r1, #0
    str r1, [r0, #RTC_CTRL]

    /* Grava os valores */
    str r4, [r0, #RTC_DAYS]
    str r5, [r0, #RTC_MONTHS]
    str r6, [r0, #RTC_YEARS]
    str r7, [r0, #RTC_HOURS]
    str r8, [r0, #RTC_MINUTES]
    str r9, [r0, #RTC_SECONDS]

    /* Reativa RTC */
    mov r1, #1
    str r1, [r0, #RTC_CTRL]

    ldr r0, =adjust_done
    bl .print_string

    ldmfd sp!, {r4-r9,lr}

    b .main_loop


/********************************************************
 * WATCHDOG DISABLE
 ********************************************************/

.disable_wdt:

    stmfd sp!, {r0-r1,lr}

    ldr r0, =WDT_BASE

    ldr r1, =0xAAAA
    str r1, [r0, #0x48]

    bl .poll_wdt_write

    ldr r1, =0x5555
    str r1, [r0, #0x48]

    bl .poll_wdt_write

    ldmfd sp!, {r0-r1,pc}


.poll_wdt_write:

    ldr r1, [r0, #0x34]
    tst r1, #(1<<4)
    bne .poll_wdt_write

    bx lr


/********************************************************
 * DELAY
 ********************************************************/

.delay:

    ldr r1, =0x0FFFFFFF

.delay_loop:

    subs r1, r1, #1
    bne .delay_loop

    bx lr


/********************************************************
 * DATA E STRINGS
 ********************************************************/

.data

hello:
    .asciz "\r\n================================\r\nRELOGIO BEAGLEBONE BLACK\r\n================================\r\n"

instructions:
    .asciz "Pressione A para ajustar data e hora.\r\n\r\n"

date_label:
    .asciz "Data: "

time_label:
    .asciz "Hora: "

day_month_separator:
    .asciz " de "

year_separator:
    .asciz " de "

century:
    .asciz "20"

colon:
    .asciz ":"

newline:
    .asciz "\r\n"

adjust_title:
    .asciz "\r\n=== AJUSTE DO RELOGIO ===\r\n"

prompt_day:
    .asciz "Dia (DD): "

prompt_month:
    .asciz "Mes (MM): "

prompt_year:
    .asciz "Ano (YY): "

prompt_hour:
    .asciz "Hora (HH): "

prompt_minute:
    .asciz "Minuto (MM): "

prompt_second:
    .asciz "Segundo (SS): "

adjust_done:
    .asciz "\r\nRelogio atualizado!\r\n\r\n"


/* Tabela dos meses */

month_table:
    .word january
    .word february
    .word march
    .word april
    .word may
    .word june
    .word july
    .word august
    .word september
    .word october
    .word november
    .word december

january:
    .asciz "Janeiro"

february:
    .asciz "Fevereiro"

march:
    .asciz "Marco"

april:
    .asciz "Abril"

may:
    .asciz "Maio"

june:
    .asciz "Junho"

july:
    .asciz "Julho"

august:
    .asciz "Agosto"

september:
    .asciz "Setembro"

october:
    .asciz "Outubro"

november:
    .asciz "Novembro"

december:
    .asciz "Dezembro"
