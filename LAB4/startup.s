.global _start

/* Clock */
.equ CM_PER_GPIO1_CLKCTRL, 0x44e000AC
.equ CM_RTC_RTC_CLKCTRL, 0x44E00800
.equ CM_RTC_CLKSTCTRL,  0x44E00804

/* Watch Dog Timer */
.equ WDT_BASE, 0x44E35000

/* GPIO */
.equ GPIO1_OE, 0x4804C134
.equ GPIO1_SETDATAOUT, 0x4804C194
.equ GPIO1_CLEARDATAOUT, 0x4804C190

/* RTC */
.equ RTC_BASE,    0x44E3E000
.equ RTC_SECONDS, 0x00
.equ RTC_MINUTES, 0x04
.equ RTC_HOURS,   0x08
.equ RTC_DAYS,    0x0C
.equ RTC_MONTHS,  0x10
.equ RTC_YEARS,   0x14
.equ RTC_CTRL,    0x40
.equ RTC_STATUS,  0x44
.equ RTC_OSC,     0x54
.equ RTC_KICK0,   0x6C
.equ RTC_KICK1,   0x70

/* UART */
.equ UART0_BASE, 0x44E09000
.equ UART_LSR,   0x14

/* CPSR */
.equ CPSR_I,   0x80
.equ CPSR_F,   0x40
.equ CPSR_SVC, 0x13

/* Pilha (DDR, acima do codigo) */
.equ STACK_TOP, 0x81000000


/* Vector table */
_vector_table:
    ldr   pc, _reset     /* reset - _start           */
    ldr   pc, _undf      /* undefined - _undf        */
    ldr   pc, _swi       /* SWI - _swi               */
    ldr   pc, _pabt      /* program abort - _pabt    */
    ldr   pc, _dabt      /* data abort - _dabt       */
    nop                  /* reserved                 */
    ldr   pc, _irq       /* IRQ - read the VIC       */
    ldr   pc, _fiq       /* FIQ - _fiq               */

_reset: .word _start
_undf:  .word 0x4030CE24 /* undefined               */
_swi:   .word 0x4030CE28 /* SWI                     */
_pabt:  .word 0x4030CE2C /* program abort           */
_dabt:  .word 0x4030CE30 /* data abort              */
         nop
_irq:   .word 0x4030CE38  /* IRQ                     */
_fiq:   .word 0x4030CE3C  /* FIQ                     */


/* Startup Code */
_start:
    /* modo SVC, IRQ e FIQ desabilitados */
    mrs r0, cpsr
    bic r0, r0, #0x1F
    orr r0, r0, #CPSR_SVC
    orr r0, r0, #(CPSR_I|CPSR_F)
    msr cpsr, r0

    ldr sp, =STACK_TOP

    /* Hardware setup */
    bl gpio_setup
    bl rtc_setup
    bl disable_wdt

    ldr r0, =msg_boas_vindas
    bl print_string

    /* RTC sem data valida? entao pede o ajuste agora */
    bl rtc_valid
    cmp r0, #0
    bne start_ok
    ldr r0, =msg_nao_ajustado
    bl print_string
    bl set_clock
start_ok:
    mov r6, #0xFF                @ ultimo segundo exibido (nenhum ainda)

/* Main Loop */
main_loop:
    /* tecla 'a' / 'A' abre o ajuste */
    bl uart_poll
    cmp r0, #'a'
    cmpne r0, #'A'
    bne no_key
    bl set_clock
    mov r6, #0xFF                @ forca o redesenho
no_key:

    /* so redesenha quando o segundo muda */
    bl rtc_wait_ready
    ldr r1, =RTC_BASE
    ldr r0, [r1, #RTC_SECONDS]
    and r0, r0, #0x7F
    cmp r0, r6
    beq main_loop
    mov r6, r0

    /* LED USR0 alterna a cada segundo */
    ldr r1, =(1<<21)
    tst r0, #1
    ldreq r2, =GPIO1_CLEARDATAOUT
    ldrne r2, =GPIO1_SETDATAOUT
    str r1, [r2]

    bl print_clock
    b main_loop


/********************************************************
GPIO SETUP
********************************************************/
gpio_setup:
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
RTC SETUP
********************************************************/
rtc_setup:
    stmfd sp!,{r0-r1,lr}

    /*  Clock enable for RTC TRM 8.1.12.6.1 */
    ldr r0, =CM_RTC_CLKSTCTRL
    ldr r1, =0x2
    str r1, [r0]
    ldr r0, =CM_RTC_RTC_CLKCTRL
    str r1, [r0]

    /* Disable write protection TRM 20.3.5.23 e 20.3.5.24 */
    ldr r0, =RTC_BASE
    ldr r1, =0x83E70B13
    str r1, [r0, #RTC_KICK0]
    ldr r1, =0x95A4F1E0
    str r1, [r0, #RTC_KICK1]

    /* Select external clock */
    ldr r1, =0x48
    str r1, [r0, #RTC_OSC]

    /* Enable RTC (modo 24 h) */
    ldr r1, =0x01
    str r1, [r0, #RTC_CTRL]

    ldmfd sp!,{r0-r1,pc}

/********************************************************
Espera o RTC terminar de atualizar os registradores
(RTC_STATUS.BUSY = bit 0), com limite de tentativas.
********************************************************/
rtc_wait_ready:
    stmfd sp!,{r0-r2,lr}
    ldr r1, =RTC_BASE
    ldr r2, =0x20000
rw_loop:
    ldr r0, [r1, #RTC_STATUS]
    tst r0, #1
    beq rw_done
    subs r2, r2, #1
    bne rw_loop
rw_done:
    ldmfd sp!,{r0-r2,pc}

/********************************************************
RTC valido? r0 = 1 se mes em 1..12 e dia em 1..31, senao 0
********************************************************/
rtc_valid:
    stmfd sp!,{r1,lr}
    bl rtc_wait_ready
    ldr r1, =RTC_BASE
    ldr r0, [r1, #RTC_MONTHS]
    and r0, r0, #0x1F
    bl bcd_to_bin
    sub r0, r0, #1
    cmp r0, #12
    bhs rv_invalid
    ldr r0, [r1, #RTC_DAYS]
    and r0, r0, #0x3F
    bl bcd_to_bin
    sub r0, r0, #1
    cmp r0, #31
    bhs rv_invalid
    mov r0, #1
    b rv_end
rv_invalid:
    mov r0, #0
rv_end:
    ldmfd sp!,{r1,pc}

/********************************************************
Conversoes BCD <-> binario (0..99)
********************************************************/
bcd_to_bin:                      @ r0 = BCD  ->  r0 = binario
    stmfd sp!,{r1,lr}
    and r1, r0, #0xF
    mov r0, r0, lsr #4
    and r0, r0, #0xF
    add r0, r0, r0, lsl #2       @ dezenas * 5
    add r0, r1, r0, lsl #1       @ unidade + dezenas * 10
    ldmfd sp!,{r1,pc}

bin_to_bcd:                      @ r0 = binario (0..99)  ->  r0 = BCD
    stmfd sp!,{r1-r3,r12,lr}
    mov r1, #10
    bl udivmod
    mov r0, r0, lsl #4
    orr r0, r0, r1
    ldmfd sp!,{r1-r3,r12,pc}

/********************************************************
Divisao sem sinal (o Cortex-A8 nao tem UDIV)
 Entrada: r0 = numerador, r1 = denominador
 Saida:   r0 = quociente, r1 = resto   (altera r2, r3, r12)
********************************************************/
udivmod:
    mov r2, r0
    mov r0, #0
    mov r3, #0
    mov r12, #32
ud_loop:
    movs r2, r2, lsl #1          @ bit mais alto do numerador vai para o carry
    adc r3, r3, r3               @ resto = resto*2 + carry
    cmp r3, r1
    subcs r3, r3, r1             @ resto >= denominador: subtrai
    adc r0, r0, r0               @ e entra 1 no quociente (carry do cmp)
    subs r12, r12, #1
    bne ud_loop
    mov r1, r3
    bx lr

/********************************************************
Dia da semana (Sakamoto), anos 2000..2099
 Entrada: r0 = dia (1..31), r1 = mes (1..12), r2 = ano 0..99
 Saida:   r0 = 0 (domingo) .. 6 (sabado)
********************************************************/
weekday:
    stmfd sp!,{r4-r6,lr}
    mov r4, r0                   @ d
    ldr r5, =2000
    add r5, r5, r2               @ y = 2000 + ano
    cmp r1, #3
    sublt r5, r5, #1             @ janeiro/fevereiro contam no ano anterior
    ldr r6, =tab_dow
    sub r1, r1, #1
    ldrb r1, [r6, r1]            @ t[mes-1]
    add r4, r4, r1
    add r4, r4, r5
    mov r0, r5
    mov r1, #4
    bl udivmod
    add r4, r4, r0               @ + y/4
    mov r0, r5
    mov r1, #100
    bl udivmod
    sub r4, r4, r0               @ - y/100
    mov r0, r5
    ldr r1, =400
    bl udivmod
    add r4, r4, r0               @ + y/400
    mov r0, r4
    mov r1, #7
    bl udivmod
    mov r0, r1                   @ resto = dia da semana
    ldmfd sp!,{r4-r6,pc}

/********************************************************
Dias do mes
 Entrada: r0 = mes (1..12), r1 = ano 0..99
 Saida:   r0 = numero de dias (altera r1, r2)
********************************************************/
dias_no_mes:
    cmp r0, #2
    beq dm_fev
    ldr r2, =tab_dim
    sub r0, r0, #1
    ldrb r0, [r2, r0]
    bx lr
dm_fev:
    ands r1, r1, #3              @ 2000..2099: bissexto se ano multiplo de 4
    moveq r0, #29
    movne r0, #28
    bx lr

/********************************************************
Mostra a linha do relogio (le o RTC e escreve na UART)
********************************************************/
print_clock:
    stmfd sp!,{r4-r10,lr}
    bl rtc_wait_ready
    ldr r1, =RTC_BASE
    ldr r4, [r1, #RTC_SECONDS]
    ldr r5, [r1, #RTC_MINUTES]
    ldr r6, [r1, #RTC_HOURS]
    ldr r7, [r1, #RTC_DAYS]
    ldr r8, [r1, #RTC_MONTHS]
    ldr r9, [r1, #RTC_YEARS]
    and r4, r4, #0x7F            @ segundos (BCD)
    and r5, r5, #0x7F            @ minutos  (BCD)
    and r6, r6, #0x3F            @ horas    (BCD, 24 h)
    and r7, r7, #0x3F            @ dia      (BCD)
    and r8, r8, #0x1F            @ mes      (BCD)
    and r9, r9, #0xFF            @ ano      (BCD, 2 digitos)

    /* dia, mes e ano em binario para calcular o dia da semana */
    mov r0, r7
    bl bcd_to_bin
    mov r10, r0                  @ r10 = dia
    mov r0, r8
    bl bcd_to_bin
    cmp r0, #1
    movlo r0, #1
    cmp r0, #12
    movhi r0, #12
    mov r8, r0                   @ r8 = mes (1..12, binario)
    mov r0, r9
    bl bcd_to_bin
    mov r2, r0                   @ r2 = ano (0..99)
    mov r0, r10
    mov r1, r8
    bl weekday                   @ r0 = dia da semana

    mov r10, r0
    mov r0, #13                  @ '\r': volta ao inicio da linha
    bl uart_putc
    ldr r1, =tab_semana
    ldr r0, [r1, r10, lsl #2]
    bl print_string              @ "Terca-feira"
    ldr r0, =txt_virgula
    bl print_string              @ ", "
    mov r0, r7
    bl print_bcd_sem_zero        @ "10"
    ldr r0, =txt_de
    bl print_string              @ " de "
    sub r0, r8, #1
    ldr r1, =tab_meses
    ldr r0, [r1, r0, lsl #2]
    bl print_string              @ "Novembro"
    ldr r0, =txt_de
    bl print_string              @ " de "
    ldr r0, =txt_20
    bl print_string              @ "20"
    mov r0, r9
    bl print_bcd2                @ "26"
    ldr r0, =txt_sep
    bl print_string              @ " - "
    mov r0, r6
    bl print_bcd2                @ hh
    mov r0, #':'
    bl uart_putc
    mov r0, r5
    bl print_bcd2                @ mm
    mov r0, #':'
    bl uart_putc
    mov r0, r4
    bl print_bcd2                @ ss
    ldr r0, =txt_clear
    bl print_string              @ apaga o resto da linha
    ldmfd sp!,{r4-r10,pc}

/********************************************************
Ajuste do relogio pelo terminal serial
 Pergunta ano, mes, dia, hora, minuto e segundo. ESC cancela.
********************************************************/
set_clock:
    stmfd sp!,{r4-r10,lr}
    ldr r0, =msg_ajuste
    bl print_string

    /* ano (YYYY) */
    ldr r0, =msg_ano
    mov r1, #4
    ldr r2, =2000
    ldr r3, =2099
    bl ask
    cmp r1, #0
    bne sc_cancel
    ldr r1, =2000
    sub r4, r0, r1               @ r4 = ano 0..99

    /* mes */
    ldr r0, =msg_mes
    mov r1, #2
    mov r2, #1
    mov r3, #12
    bl ask
    cmp r1, #0
    bne sc_cancel
    mov r5, r0                   @ r5 = mes

    /* dia (limite depende do mes e do ano) */
    mov r0, r5
    mov r1, r4
    bl dias_no_mes
    mov r3, r0
    ldr r0, =msg_dia
    mov r1, #2
    mov r2, #1
    bl ask
    cmp r1, #0
    bne sc_cancel
    mov r6, r0                   @ r6 = dia

    /* hora */
    ldr r0, =msg_hora
    mov r1, #2
    mov r2, #0
    mov r3, #23
    bl ask
    cmp r1, #0
    bne sc_cancel
    mov r7, r0                   @ r7 = hora

    /* minuto */
    ldr r0, =msg_min
    mov r1, #2
    mov r2, #0
    mov r3, #59
    bl ask
    cmp r1, #0
    bne sc_cancel
    mov r8, r0                   @ r8 = minuto

    /* segundo */
    ldr r0, =msg_seg
    mov r1, #2
    mov r2, #0
    mov r3, #59
    bl ask
    cmp r1, #0
    bne sc_cancel
    mov r9, r0                   @ r9 = segundo

    /* grava no RTC (para o relogio, escreve em BCD, volta a rodar) */
    bl rtc_wait_ready
    ldr r10, =RTC_BASE
    mov r0, #0
    str r0, [r10, #RTC_CTRL]     @ STOP_RTC = 0
    mov r0, r4
    bl bin_to_bcd
    str r0, [r10, #RTC_YEARS]
    mov r0, r5
    bl bin_to_bcd
    str r0, [r10, #RTC_MONTHS]
    mov r0, r6
    bl bin_to_bcd
    str r0, [r10, #RTC_DAYS]
    mov r0, r7
    bl bin_to_bcd
    str r0, [r10, #RTC_HOURS]
    mov r0, r8
    bl bin_to_bcd
    str r0, [r10, #RTC_MINUTES]
    mov r0, r9
    bl bin_to_bcd
    str r0, [r10, #RTC_SECONDS]
    mov r0, #1
    str r0, [r10, #RTC_CTRL]     @ RTC volta a contar

    ldr r0, =msg_ok
    bl print_string
    b sc_end

sc_cancel:
    ldr r0, =msg_cancelado
    bl print_string
sc_end:
    ldmfd sp!,{r4-r10,pc}

/********************************************************
Pergunta um numero e repete ate ficar dentro do intervalo
 Entrada: r0 = texto da pergunta, r1 = quantidade de digitos,
          r2 = minimo, r3 = maximo
 Saida:   r0 = valor, r1 = 0 (ok) ou 1 (cancelado com ESC)
********************************************************/
ask:
    stmfd sp!,{r4-r7,lr}
    mov r4, r0
    mov r5, r1
    mov r6, r2
    mov r7, r3
ask_again:
    mov r0, r4
    bl print_string
    mov r0, r5
    bl read_number
    cmp r1, #0
    bne ask_end                  @ cancelado
    cmp r0, r6
    blo ask_invalid
    cmp r0, r7
    bhi ask_invalid
    mov r1, #0
    b ask_end
ask_invalid:
    ldr r0, =msg_invalido
    bl print_string
    b ask_again
ask_end:
    ldmfd sp!,{r4-r7,pc}

/********************************************************
Le N digitos decimais da UART (com eco); ignora outras teclas
 Entrada: r0 = N
 Saida:   r0 = valor, r1 = 0 (ok) ou 1 (ESC)
********************************************************/
read_number:
    stmfd sp!,{r4-r6,lr}
    mov r4, r0
    mov r5, #0
rn_loop:
    cmp r4, #0
    beq rn_ok
    bl uart_getc
    cmp r0, #0x1B
    beq rn_cancel
    cmp r0, #'0'
    blo rn_loop
    cmp r0, #'9'
    bhi rn_loop
    bl uart_putc                 @ eco
    sub r0, r0, #'0'
    add r5, r5, r5, lsl #2       @ acc * 5
    mov r5, r5, lsl #1           @ acc * 10
    add r5, r5, r0
    sub r4, r4, #1
    b rn_loop
rn_ok:
    ldr r0, =txt_crlf
    bl print_string
    mov r0, r5
    mov r1, #0
    b rn_end
rn_cancel:
    mov r1, #1
rn_end:
    ldmfd sp!,{r4-r6,pc}

/********************************************************
Imprime um byte BCD como dois digitos (r0)
********************************************************/
print_bcd2:
    stmfd sp!,{r0-r1,lr}
    mov r1, r0
    mov r0, r1, lsr #4
    and r0, r0, #0xF
    add r0, r0, #0x30
    bl uart_putc
    and r0, r1, #0xF
    add r0, r0, #0x30
    bl uart_putc
    ldmfd sp!,{r0-r1,pc}

/********************************************************
Imprime um byte BCD sem zero a esquerda (r0)
********************************************************/
print_bcd_sem_zero:
    stmfd sp!,{r0-r1,lr}
    mov r1, r0
    mov r0, r1, lsr #4
    ands r0, r0, #0xF
    addne r0, r0, #0x30
    blne uart_putc
    and r0, r1, #0xF
    add r0, r0, #0x30
    bl uart_putc
    ldmfd sp!,{r0-r1,pc}

/********************************************************
Imprime uma string ate o '\0'
// R0 -> Endereco da string
********************************************************/
print_string:
    stmfd sp!,{r0-r2,lr}
    mov r1, r0
ps_loop:
    ldrb r0,[r1],#1
    cmp r0, #0
    beq ps_end
    bl uart_putc
    b ps_loop
ps_end:
    ldmfd sp!,{r0-r2,pc}

/********************************************************
UART0 PUTC (Default configuration)
********************************************************/
uart_putc:
    stmfd sp!,{r1-r2,lr}
    ldr     r1, =UART0_BASE
wait_tx_fifo_empty:
    ldr r2, [r1, #UART_LSR]
    and r2, r2, #(1<<5)
    cmp r2, #0
    beq wait_tx_fifo_empty
    strb    r0, [r1]
    ldmfd sp!,{r1-r2,pc}

/********************************************************
UART0 GETC (bloqueante)
********************************************************/
uart_getc:
    stmfd sp!,{r1-r2,lr}
    ldr     r1, =UART0_BASE
wait_rx_fifo:
    ldr r2, [r1, #UART_LSR]
    and r2, r2, #(1<<0)
    cmp r2, #0
    beq wait_rx_fifo
    ldrb    r0, [r1]
    ldmfd sp!,{r1-r2,pc}

/********************************************************
UART0 POLL (nao bloqueante): r0 = tecla recebida ou 0
********************************************************/
uart_poll:
    stmfd sp!,{r1-r2,lr}
    ldr     r1, =UART0_BASE
    ldr r2, [r1, #UART_LSR]
    tst r2, #1
    moveq r0, #0
    beq up_end
       ldrb r0, [r1]
    bl uart_putc
up_end:
    ldmfd sp!,{r1-r2,pc}

/********************************************************
  WDT disable sequence (see TRM 20.4.3.8):
    1- Write XXXX AAAAh in WDT_WSPR.
    2- Poll for posted write to complete using WDT_WWPS.W_PEND_WSPR. (bit 4)
    3- Write XXXX 5555h in WDT_WSPR.
    4- Poll for posted write to complete using WDT_WWPS.W_PEND_WSPR. (bit 4)
********************************************************/
disable_wdt:
    stmfd sp!,{r0-r1,lr}
    ldr r0, =WDT_BASE

    ldr r1, =0xAAAA
    str r1, [r0, #0x48]
    bl poll_wdt_write

    ldr r1, =0x5555
    str r1, [r0, #0x48]
    bl poll_wdt_write

    ldmfd sp!,{r0-r1,pc}

poll_wdt_write:
    ldr r1, [r0, #0x34]
    and r1, r1, #(1<<4)
    cmp r1, #0
    bne poll_wdt_write
    bx lr

.ltorg

/********************************************************
Textos e tabelas (so ASCII, para qualquer terminal)
********************************************************/
msg_boas_vindas:  .asciz "\r\n=== Relogio BeagleBone Black ===\r\nTecle 'a' para ajustar data e hora.\r\n\r\n"
msg_nao_ajustado: .asciz "Relogio ainda nao ajustado.\r\n"
msg_ajuste:       .asciz "\r\n\r\n--- Ajuste do relogio (ESC cancela) ---\r\n"
msg_ano:          .asciz "Ano (AAAA, 2000-2099): "
msg_mes:          .asciz "Mes (MM): "
msg_dia:          .asciz "Dia (DD): "
msg_hora:         .asciz "Hora (HH): "
msg_min:          .asciz "Minuto (MM): "
msg_seg:          .asciz "Segundo (SS): "
msg_invalido:     .asciz "Valor invalido, tente de novo.\r\n"
msg_ok:           .asciz "Relogio ajustado.\r\n\r\n"
msg_cancelado:    .asciz "\r\nAjuste cancelado.\r\n\r\n"
txt_crlf:         .asciz "\r\n"
txt_virgula:      .asciz ", "
txt_de:           .asciz " de "
txt_20:           .asciz "20"
txt_sep:          .asciz " - "
txt_clear:        .asciz "\033[K"

s_dom: .asciz "Domingo"
s_seg: .asciz "Segunda-feira"
s_ter: .asciz "Terca-feira"
s_qua: .asciz "Quarta-feira"
s_qui: .asciz "Quinta-feira"
s_sex: .asciz "Sexta-feira"
s_sab: .asciz "Sabado"

m_jan: .asciz "Janeiro"
m_fev: .asciz "Fevereiro"
m_mar: .asciz "Marco"
m_abr: .asciz "Abril"
m_mai: .asciz "Maio"
m_jun: .asciz "Junho"
m_jul: .asciz "Julho"
m_ago: .asciz "Agosto"
m_set: .asciz "Setembro"
m_out: .asciz "Outubro"
m_nov: .asciz "Novembro"
m_dez: .asciz "Dezembro"

tab_dow: .byte 0,3,2,5,0,3,5,1,4,6,2,4
tab_dim: .byte 31,28,31,30,31,30,31,31,30,31,30,31

.align 2
tab_semana: .word s_dom, s_seg, s_ter, s_qua, s_qui, s_sex, s_sab
tab_meses:  .word m_jan, m_fev, m_mar, m_abr, m_mai, m_jun, m_jul, m_ago, m_set, m_out, m_nov, m_dez