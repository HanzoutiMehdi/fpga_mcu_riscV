/*
 * PicoRV32 startup + interrupt entry.
 *
 * 0x00  reset   (PROGADDR_RESET)
 * 0x10  irq     (PROGADDR_IRQ)
 *
 * PicoRV32 does not use the standard RISC-V mtvec/mcause CSRs. On an
 * interrupt it jumps to 0x10 with
 *   q0 = return address, q1 = bitmask of the interrupts being serviced
 * and further interrupts disabled until "retirq". See src/picorv32.h.
 */
#include "picorv32.h"

    .section .text.start, "ax"
    .global _start
    .option push
    .option norvc
_start:
    j       reset_handler

    .org    0x10
irq_entry:
    addi    sp, sp, -64
    sw      ra,  0(sp)
    sw      t0,  4(sp)
    sw      t1,  8(sp)
    sw      t2, 12(sp)
    sw      a0, 16(sp)
    sw      a1, 20(sp)
    sw      a2, 24(sp)
    sw      a3, 28(sp)
    sw      a4, 32(sp)
    sw      a5, 36(sp)
    sw      a6, 40(sp)
    sw      a7, 44(sp)
    sw      t3, 48(sp)
    sw      t4, 52(sp)
    sw      t5, 56(sp)
    sw      t6, 60(sp)

    PICORV32_GETQ(a0, 1)        /* a0 = pending irq mask           */
    PICORV32_GETQ(a1, 0)        /* a1 = interrupted PC             */
    call    irq_handler         /* void irq_handler(u32 irqs, u32 pc) */

    lw      ra,  0(sp)
    lw      t0,  4(sp)
    lw      t1,  8(sp)
    lw      t2, 12(sp)
    lw      a0, 16(sp)
    lw      a1, 20(sp)
    lw      a2, 24(sp)
    lw      a3, 28(sp)
    lw      a4, 32(sp)
    lw      a5, 36(sp)
    lw      a6, 40(sp)
    lw      a7, 44(sp)
    lw      t3, 48(sp)
    lw      t4, 52(sp)
    lw      t5, 56(sp)
    lw      t6, 60(sp)
    addi    sp, sp, 64
    PICORV32_RETIRQ()
    .option pop

reset_handler:
    .option push
    .option norelax
    la      gp, __global_pointer$
    .option pop
    la      sp, __stack_top

    /* clear .bss (code and .data are already in RAM) */
    la      t0, __bss_start
    la      t1, __bss_end
1:  bgeu    t0, t1, 2f
    sw      zero, 0(t0)
    addi    t0, t0, 4
    j       1b
2:
    call    main

    /* main returned: park the CPU */
3:  PICORV32_WAITIRQ(zero)
    j       3b
