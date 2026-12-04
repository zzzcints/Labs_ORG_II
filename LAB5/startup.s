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
.equ RTC_BASE, 0x44E3E000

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

    /* init */
    mrs r0, cpsr
    bic r0, r0, #0x1F            // clear mode bits
    orr r0, r0, #CPSR_SVC        // set SVC mode
    orr r0, r0, #(CPSR_I|CPSR_F) // disable IRQ and FIQ
    msr cpsr, r0

    /* Hardware setup */
    bl .gpio_setup
    bl .rtc_setup
    bl .disable_wdt


    
    // Imprime dados da cache
    bl .cache_info


    /* Print Hello World */
    adr r0, hello
    bl .print_string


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
GPIO SETUP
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
/********************************************************/
/********************************************************
RTC SETUP 
********************************************************/
.rtc_setup:

    /* Save context */	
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
    str r1, [r0, #0x6c]
    ldr r1, =0x95A4F1E0
    str r1, [r0, #0x70]
    
    /* Select external clock*/
    ldr r1, =0x48
    str r1, [r0, #0x54]

    /* Interrupt setup */
    //ldr r1, =0x4     /* interrupt every second */
    //ldr r1, =0x5     /* interrupt every minute */
    //ldr r1, =0x6     /* interrupt every hour */
    //str r1, [r0, #0x48]

    /* Enable RTC */
    ldr r0, =RTC_BASE
    ldr r1, =0x01
    str r1, [r0, #0x40]    

    /* Load context */	
    ldmfd sp!,{r0-r1,pc}

/********************************************************/

/********************************************************
Division
//Input  --> Num: R0, Den: R1 
//Output --> Quot: R0, Rem: R2
********************************************************/
div:
    mov r2, r0
    mov r3, r1
    mov r0, #0
div_loop:
    cmp r2,r3
    blt fim_div 
    sub r2, r2, r3
    add r0, r0, #1
    b div_loop
fim_div:
    bx lr  
/********************************************************/


/********************************************************
Converte int (de de 0 a 99) to ascii
********************************************************/
.int_to_ascii:
    stmfd sp!,{r0-r2,lr}
    mov r1, #10
    bl div
    add r0, r0, #0x30
    bl .uart_putc
    add r0, r2, #0x30
    bl .uart_putc
    ldmfd sp!, {r0-r2, pc}
/********************************************************/

/********************************************************
Imprime hora do RTC
(see TRM 20.3.5.1 - 20.3.5.3)
********************************************************/
.rtc_to_ascii:
    stmfd sp!,{r0-r2,lr} 
    mov r0, r0, LSR #4
    add r0, r0,#0x30
    bl .uart_putc
    and r0, r2, #0x0f
    add r0,r0,#0x30
    bl .uart_putc
    ldmfd sp!, {r0-r2, pc}

.print_time:
    stmfd sp!,{r0-r2,lr}
    ldr r1,=RTC_BASE
    ldrb r2, [r1, #8] //hours
    and r0, r2, #0x30
    bl .rtc_to_ascii

    ldr r0,=':'
    bl .uart_putc

    ldrb r2, [r1, #4] //minutes
    and r0, r2, #0x70
    bl .rtc_to_ascii

    ldr r0,=':'
    bl .uart_putc

    ldrb r2, [r1, #0] //seconds
    and r0, r2, #0x70
    bl .rtc_to_ascii

    ldr r0,='\r'
    bl .uart_putc
    ldmfd sp!, {r0-r2, pc}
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
Imprime informações da cache (CORTEX A8 TRM - 3.2.23)

To access the Cache Size Identification Register, read CP15 with:
MRC p15, 1, <Rd>, c0, c0, 0; Cache Size Identification Register


[31] WT Indicates support available for write-through: 0 = No / 1 = Yes
[30] WB Indicates support available for write-back: 0 = No / 1 = Yes
[29] RA Indicates support available for read allocation:  0 = No / 1 = Yes
[28] WA Indicates support available for write allocation: 0 = No / 1 = Yes
[27:13] NumSets Indicates number of sets - 1.
[12:3] Associativity Indicates number of ways - 1.
[2:0] LineSize Indicates (log 2 (number of words in cache line)) - 2.
/********************************************************/
.cache_info:
    stmfd sp!,{r0-r6,lr}

    /* Seleciona a cache L1 de dados (CSSELR = 0) antes de ler o CCSIDR.
       Sem isso, o CCSIDR descreve a cache que o U-Boot deixou selecionada. */
    mov r0, #0
    MCR p15, 2, r0, c0, c0, 0 // Cache Size Selection Register
    isb

    MRC p15, 1, r2, c0, c0, 0 // Cache Size Identification Register

    /* WT */
    ldr r0, =WT
    bl .print_string

    tst r2, #(1<<31)    
    ldrne r0, =YES
    ldreq r0, =NO
    bl .print_string

    /* WB */
    ldr r0, =WB
    bl .print_string

    tst r2, #(1<<30)    
    ldrne r0, =YES
    ldreq r0, =NO
    bl .print_string

    /* Number of Sets */     //[27:13] NumSets Indicates number of sets - 1
    ldr r0, =CacheNumSets
    bl .print_string

    mov r0, r2, LSR #13
    ldr r1, =0x7FFF
    and r0, r0,r1
    add r4, r0, #1              // r4 = numero de sets
    mov r0, r4
    bl .print_dec
    ldr r0,=CRLF
    bl .print_string

    /* Associativity */
    ldr r0, =CacheAssociativity //[12:3] Associativity Indicates number of ways - 1.
    bl .print_string

    mov r0, r2, LSR #3
    ldr r1, =0x3FF
    and r0, r0,r1
    add r5, r0, #1              // r5 = numero de ways
    mov r0, r5
    bl .print_dec
    ldr r0,=CRLF
    bl .print_string

    /* Line Size: [2:0] = log2(words por linha) - 2 */
    and r6, r2, #7
    add r6, r6, #2              // r6 = log2(words por linha)

    ldr r0, =CacheLineBytes
    bl .print_string
    mov r0, #4
    mov r0, r0, LSL r6          // bytes = 4 * words = 1 << (log2(words) + 2)
    bl .print_dec
    ldr r0,=CRLF
    bl .print_string

    ldr r0, =CacheLineWords
    bl .print_string
    mov r0, #1
    mov r0, r0, LSL r6          // words por linha = 1 << log2(words)
    bl .print_dec
    ldr r0,=CRLF
    bl .print_string

    /* Cache Size (KB) = sets * ways * bytes por linha / 1024 */
    ldr r0, =CacheSizeKB
    bl .print_string
    mul r0, r4, r5              // sets * ways
    add r1, r6, #2              // log2(bytes por linha)
    mov r0, r0, LSL r1          // * bytes por linha
    mov r0, r0, LSR #10         // / 1024
    bl .print_dec
    ldr r0,=CRLF
    bl .print_string


.end_cache_info:
    ldmfd sp!,{r0-r6,pc}
/********************************************************/

hello: .asciz "Hello world!!!\n\r"
ascii: .asciz "0123456789ABCDEF"
dash: .asciz "-------------------------\n\r"
hex_prefix: .asciz "0x"
CRLF: .asciz "\n\r"


YES: .asciz "Yes\n\r"
NO: .asciz "No\n\r"
WT: .asciz "Write-through supported: " 
WB: .asciz "Write-back supported: "
CacheNumSets: .asciz "Sets: "
CacheAssociativity: .asciz "Ways: "
CacheLineBytes: .asciz "Line size (bytes): "
CacheLineWords: .asciz "Line size (words): "
CacheSizeKB: .asciz "Cache size (KB): "

dump_separator: .asciz "  :  "

.align 2                /* o codigo dos outros .s vem depois das strings */