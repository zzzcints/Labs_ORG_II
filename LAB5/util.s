/********************************************************
Limpa a seção BSS
/********************************************************/
.clear_bss:
    stmfd sp!,{r0-r2,lr}
    ldr     r0, =__bss_start__
    ldr     r1, =__bss_size__
    add     r1, r0
    mov     r2, #0
0:
    cmp     r0, r1
    strlt   r2, [r0], #4
    blt     0b
    ldmfd sp!,{r0-r2,pc}

/********************************************************
Imprime n caracteres de uma string
// R0 -> Endereço da string R1-> Número de caracteres
/********************************************************/
.print_nstring:
    stmfd sp!,{r0-r2,lr}
    mov r2, r0
.print_n:
    ldrb r0,[r2],#1
    bl .uart_putc
    subs r1, r1, #1
    beq .end_print_n
    b .print_n
    
.end_print_n:
    ldmfd sp!,{r0-r2,pc}
    
/********************************************************/

/********************************************************
Converte HEX para ASCII
********************************************************/
.hex_to_ascii:
    stmfd sp!,{r0-r3,lr}
    mov r1, r0

    mov r0, #0
    mov r3, #28
    ldr r2, =ascii

ascii_loop:
    mov r0, r1, LSR r3
    and r0, r0, #0x0f 
    ldrb r0, [r2, r0]
    bl .uart_putc
    subs r3, r3, #4
    bne ascii_loop
    mov r0, r1
    and r0, r0, #0x0f 
    ldrb r0, [r2, r0]
    bl .uart_putc

    ldmfd sp!,{r0-r3,pc}
/********************************************************/


/********************************************************
Imprime numero inteiro sem sinal em decimal
Entrada: R0 = numero
********************************************************/
.print_dec:
    stmfd sp!, {r0-r4, lr}

    mov r4, #0              @ contador de digitos

    cmp r0, #0
    bne .print_dec_convert

    mov r0, #'0'
    bl .uart_putc
    b .print_dec_end

.print_dec_convert:
    mov r1, #10

.print_dec_loop:
    bl div                 @ R0 = quociente, R2 = resto
    stmfd sp!, {r2}        @ guarda o resto
    add r4, r4, #1

    cmp r0, #0
    bne .print_dec_loop

.print_dec_output:
    ldmfd sp!, {r0}        @ recupera o resto
    add r0, r0, #'0'
    bl .uart_putc

    subs r4, r4, #1
    bne .print_dec_output

.print_dec_end:
    ldmfd sp!, {r0-r4, pc}
/********************************************************/

