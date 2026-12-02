/* Clock */
.equ CM_PER_GPIO1_CLKCTRL, 0x44e000AC

/* Watch Dog Timer */
.equ WDT_BASE, 0x44E35000

/* GPIO */
.equ GPIO1_OE, 0x4804C134
.equ GPIO1_SETDATAOUT, 0x4804C194
.equ GPIO1_CLEARDATAOUT, 0x4804C190

/* UART */
.equ UART0_BASE, 0x44E09000

/* CPSR */
.equ CPSR_I,   0x80
.equ CPSR_F,   0x40
.equ CPSR_IRQ, 0x12
.equ CPSR_USR, 0x10
.equ CPSR_FIQ, 0x11
.equ CPSR_SVC, 0x13
.equ CPSR_ABT, 0x17
.equ CPSR_UND, 0x1B
.equ CPSR_SYS, 0x1F


/* Startup Code */
.global _start
_start:
    /* init */
    mrs r0, cpsr
    bic r0, r0, #0x1F @ clear mode bits
    orr r0, r0, #CPSR_SVC        // set SVC mode
    orr r0, r0, #(CPSR_I|CPSR_F) // disable IRQ and FIQ
    msr cpsr, r0

    /* Hardware setup */
    bl .gpio_setup
    bl .disable_wdt

    /* Print Hello World */
    adr r0, hello
    bl .print_string

        /* Teste da my_printf */
    ldr r0, =printf_test_format
    mov r1, #'A'
    ldr r2, =test_string
    ldr r3, =-123

    /* Argumentos adicionais: %u, %x, %X e %p */
    sub sp, sp, #16

    mvn r4, #0
    str r4, [sp, #0]       @ %u = 4294967295

    mov r5, #42
    str r5, [sp, #4]       @ %x = 2a

    ldr r6, =0xBEEF
    str r6, [sp, #8]       @ %X = BEEF

    ldr r7, =test_string
    str r7, [sp, #12]      @ %p = endereco da string

    bl .my_printf

    add sp, sp, #16


/* Main Loop */
.main_loop:
    /* logical 1 turns on the led, TRM 25.3.4.2.2.2 */
    ldr r0, =GPIO1_CLEARDATAOUT
    ldr r1, =(1<<21)
    str r1, [r0]
    bl .delay

    ldr r0, =GPIO1_SETDATAOUT
    ldr r1, =(1<<21)
    str r1, [r0]
    bl .delay

    b .main_loop    

.delay:
    ldr r1, =0xfffffff
.wait:
    sub r1, r1, #0x1
    cmp r1, #0
    bne .wait
    bx lr

/********************************************************
  Registers (see TRM 20.4.4.1):
    WDT_BASE -> 0x44E35000
    WDT_WSPR -> 0x44E35048
    WDT_WWPS -> 0x44E35034
********************************************************/
.gpio_setup:
    /* set clock for GPIO1, TRM 8.1.12.1.31 */
    ldr r0, =CM_PER_GPIO1_CLKCTRL
    ldr r1, =0x40002
    str r1, [r0]

    /* set pin 21 for output, led USR0, TRM 25.3.4.3 */
    ldr r0, =GPIO1_OE
    ldr r1, [r0]
    bic r1, r1, #(1<<21)
    str r1, [r0]
    bx lr

/********************************************************
  WDT disable sequence (see TRM 20.4.3.8):
    1- Write XXXX AAAAh in WDT_WSPR.
    2- Poll for posted write to complete using WDT_WWPS.W_PEND_WSPR. (bit 4)
    3- Write XXXX 5555h in WDT_WSPR.
    4- Poll for posted write to complete using WDT_WWPS.W_PEND_WSPR. (bit 4)
    
  Registers (see TRM 20.4.4.1):
    WDT_BASE -> 0x44E35000
    WDT_WSPR -> 0x44E35048
    WDT_WWPS -> 0x44E35034
********************************************************/
.disable_wdt: 
    /* TRM 20.4.3.8 */
    stmfd sp!,{r0-r1,lr}
    ldr r0, =WDT_BASE
    
    ldr r1, =0xAAAA
    str r1, [r0, #0x48]
    bl .poll_wdt_write

    ldr r1, =0x5555
    str r1, [r0, #0x48]
    bl .poll_wdt_write

    ldmfd sp!,{r0-r1,pc}

.poll_wdt_write:
    ldr r1, [r0, #0x34]
    and r1, r1, #(1<<4)
    cmp r1, #0
    bne .poll_wdt_write
    bx lr
/********************************************************/


/********************************************************
Imprime uma string até o '\0'
// R0 -> Endereço da string
/********************************************************/
.print_string:
    stmfd sp!,{r0-r2,lr}
    mov r1, r0
.print:
    ldrb r0,[r1],#1
    and r0, r0, #0xff
    cmp r0, #0
    beq .end_print
    bl .uart_putc
    b .print
    
.end_print:
    ldmfd sp!,{r0-r2,pc}
/********************************************************/

/********************************************************
UART0 PUTC (Default configuration)  
********************************************************/
.uart_putc:
    stmfd sp!,{r1-r2,lr}
    ldr     r1, =UART0_BASE

.wait_tx_fifo_empty:
    ldr r2, [r1, #0x14] 
    and r2, r2, #(1<<5)
    cmp r2, #0
    beq .wait_tx_fifo_empty

    strb    r0, [r1]
    ldmfd sp!,{r1-r2,pc}

/********************************************************
UART0 GETC (Default configuration)  
********************************************************/
.uart_getc:
    stmfd sp!,{r1-r2,lr}
    ldr     r1, =UART0_BASE

.wait_rx_fifo:
    ldr r2, [r1, #0x14] 
    and r2, r2, #(1<<0)
    cmp r2, #0
    beq .wait_rx_fifo

    ldrb    r0, [r1]
    ldmfd sp!,{r1-r2,pc}
/********************************************************/





.my_printf:
   
    str   r1, [sp, #0]
    str   r2, [sp, #4]
    str   r3, [sp, #8]

    mov   r4, r0          @ ponteiro do formato
    mov   r5, #0          @ indice do argumento
    mov   r8, #0          @ contador de argumentos na pilha

.printf_loop:
    ldrb  r6, [r4], #1
    cmp   r6, #0
    beq   .printf_end

    cmp   r6, #'%'
    beq   .printf_spec

    mov   r0, r6
    bl    .uart_putc
    b     .printf_loop

.printf_spec:
    ldrb  r6, [r4], #1
    cmp   r6, #0
    beq   .printf_end

    cmp   r6, #'%'
    beq   .printf_percent

    /* Busca o argumento correspondente */
    cmp   r5, #0
    beq   .arg_r1
    cmp   r5, #1
    beq   .arg_r2
    cmp   r5, #2
    beq   .arg_r3

    /* Argumentos adicionais na pilha */
    sub   r0, r5, #3
    lsl   r0, r0, #2
    add   r0, r0, #40
    ldr   r7, [sp, r0]
    b     .arg_ready

.arg_r1:
    ldr   r7, [sp, #0]
    b     .arg_ready

.arg_r2:
    ldr   r7, [sp, #4]
    b     .arg_ready

.arg_r3:
    ldr   r7, [sp, #8]

.arg_ready:
    add   r5, r5, #1

    cmp   r6, #'c'
    beq   .printf_char

    cmp   r6, #'s'
    beq   .printf_string

    cmp   r6, #'x'
    beq   .printf_hex_lower

    cmp   r6, #'X'
    beq   .printf_hex_upper

    cmp   r6, #'p'
    beq   .printf_pointer

    cmp   r6, #'u'
    beq   .printf_unsigned

    cmp   r6, #'d'
    beq   .printf_decimal

    /* Especificador desconhecido: imprime % e caractere */
    mov   r0, #'%'
    bl    .uart_putc
    mov   r0, r6
    bl    .uart_putc
    b     .printf_loop

.printf_char:
    mov   r0, r7
    bl    .uart_putc
    b     .printf_loop

.printf_string:
    mov   r0, r7
    bl    .print_string
    b     .printf_loop

.printf_hex_lower:
    mov   r0, r7
    mov   r1, #16
    mov   r2, #0
    bl    .print_number
    b     .printf_loop

.printf_hex_upper:
    mov   r0, r7
    mov   r1, #16
    mov   r2, #1
    bl    .print_number
    b     .printf_loop

.printf_pointer:
    /* Prefixo 0x */
    mov   r0, #'0'
    bl    .uart_putc
    mov   r0, #'x'
    bl    .uart_putc

    mov   r0, r7
    mov   r1, #16
    mov   r2, #0
    bl    .print_number
    b     .printf_loop

.printf_unsigned:
    mov   r0, r7
    mov   r1, #10
    mov   r2, #0
    bl    .print_number
    b     .printf_loop

.printf_decimal:
    /* Tratamento do sinal */
    cmp   r7, #0
    bge   .decimal_positive

    mov   r0, #'-'
    bl    .uart_putc
    rsb   r7, r7, #0

.decimal_positive:
    mov   r0, r7
    mov   r1, #10
    mov   r2, #0
    bl    .print_number
    b     .printf_loop

.printf_percent:
    mov   r0, #'%'
    bl    .uart_putc
    b     .printf_loop

.printf_end:
    add   sp, sp, #16
    ldmfd sp!, {r4-r8, pc}


.print_number:
    stmfd sp!, {r4-r8, lr}
    sub   sp, sp, #40

    mov   r4, r0          @ numero
    mov   r5, r1          @ base
    mov   r6, r2          @ maiusculas?
    mov   r7, #0          @ quantidade de digitos

    cmp   r4, #0
    bne   .pn_convert

    mov   r0, #'0'
    bl    .uart_putc
    b     .pn_end

.pn_convert:
    /* Extrai os digitos do numero */
    mov   r0, r4
    mov   r1, r5
    bl    .pn_divide

    /* r0 = quociente; r1 = resto */
    mov   r4, r0

    cmp   r1, #9
    ble   .pn_digit_numeric

    cmp   r6, #0
    bne   .pn_digit_upper

    add   r1, r1, #('a' - 10)
    b     .pn_save_digit

.pn_digit_upper:
    add   r1, r1, #('A' - 10)
    b     .pn_save_digit

.pn_digit_numeric:
    add   r1, r1, #'0'

.pn_save_digit:
    strb  r1, [sp, r7]
    add   r7, r7, #1

    cmp   r4, #0
    bne   .pn_convert

.pn_print:
    cmp   r7, #0
    beq   .pn_end

    sub   r7, r7, #1
    ldrb  r0, [sp, r7]
    bl    .uart_putc
    b     .pn_print

.pn_end:
    add   sp, sp, #40
    ldmfd sp!, {r4-r8, pc}


/* Divisao inteira sem sinal, por divisao binaria.
 * Entrada: r0 = dividendo, r1 = divisor
 * Saida:   r0 = quociente, r1 = resto
 * Usa 32 iteracoes, independentemente do tamanho do numero.
 */
.pn_divide:
    mov   r2, #0          @ quociente
    mov   r3, #0          @ resto parcial
    mov   r4, #31         @ indice do bit

.pn_div_loop:
    mov   r12, r0, lsr r4
    and   r12, r12, #1

    mov   r3, r3, lsl #1
    orr   r3, r3, r12

    cmp   r3, r1
    blo   .pn_div_next

    sub   r3, r3, r1
    mov   r12, #1
    mov   r12, r12, lsl r4
    orr   r2, r2, r12

.pn_div_next:
    cmp   r4, #0
    subne r4, r4, #1
    bne   .pn_div_loop

    mov   r1, r3
    mov   r0, r2
    bx    lr


hello: .asciz "Hello world!!!\n\r"

printf_test_format:
    .asciz "Teste: %c | %s | %d | %u | %x | %X | %p\n\r"

test_string:
    .asciz "Ola"