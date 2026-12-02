.main_loop:

    /* apaga todos */
    ldr r0, =GPIO1_SETDATAOUT
    ldr r1, =LED_MASK
    str r1, [r0]

    /* GPIO1_21 */
    ldr r0, =GPIO1_CLEARDATAOUT
    ldr r1, =(1<<21)
    str r1, [r0]
    bl .delay

    /* apaga todos */
    ldr r0, =GPIO1_SETDATAOUT
    ldr r1, =LED_MASK
    str r1, [r0]

    /* GPIO1_22 */
    ldr r0, =GPIO1_CLEARDATAOUT
    ldr r1, =(1<<22)
    str r1, [r0]
    bl .delay

    /* apaga todos */
    ldr r0, =GPIO1_SETDATAOUT
    ldr r1, =LED_MASK
    str r1, [r0]

    /* GPIO1_23 */
    ldr r0, =GPIO1_CLEARDATAOUT
    ldr r1, =(1<<23)
    str r1, [r0]
    bl .delay

    /* apaga todos */
    ldr r0, =GPIO1_SETDATAOUT
    ldr r1, =LED_MASK
    str r1, [r0]

    /* GPIO1_24 */
    ldr r0, =GPIO1_CLEARDATAOUT
    ldr r1, =(1<<24)
    str r1, [r0]
    bl .delay

    b .main_loop