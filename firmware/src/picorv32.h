/*
 * PicoRV32 custom interrupt instructions (custom-0 opcode 0x0B).
 *
 *   getq    rd, qs   rd = q[qs]            (q0 = return PC, q1 = irq mask)
 *   setq    qd, rs   q[qd] = rs
 *   retirq           return from interrupt (PC = q0, irqs enabled again)
 *   maskirq rd, rs   rd = old mask, mask = rs   (bit = 1: interrupt disabled)
 *   waitirq rd       sleep until an interrupt is pending, rd = pending mask
 *   timer   rd, rs   rd = old counter, counter = rs (irq 0 when it hits 0)
 *
 * Interrupt numbers in this MCU (rtl/rv32_cpu.v):
 *   0 timer, 1 ebreak/ecall/illegal instr., 2 bus error/misaligned,
 *   3 NewIP, 4 UART (axi_uartlite)
 */
#ifndef PICORV32_H
#define PICORV32_H

#define IRQ_TIMER    0
#define IRQ_EBREAK   1
#define IRQ_BUSERR   2
#define IRQ_NEWIP    3
#define IRQ_UART     4

#ifdef __ASSEMBLER__

#define PICORV32_GETQ(rd, qs)    .insn r 0x0B, 4, 0, rd, x##qs, x0
#define PICORV32_SETQ(qd, rs)    .insn r 0x0B, 2, 1, x##qd, rs, x0
#define PICORV32_RETIRQ()        .insn r 0x0B, 0, 2, x0, x0, x0
#define PICORV32_MASKIRQ(rd, rs) .insn r 0x0B, 6, 3, rd, rs, x0
#define PICORV32_WAITIRQ(rd)     .insn r 0x0B, 4, 4, rd, x0, x0
#define PICORV32_TIMER(rd, rs)   .insn r 0x0B, 6, 5, rd, rs, x0

#else

#include <stdint.h>

/* Set the interrupt mask (1 = disabled), returns the previous mask */
static inline uint32_t picorv32_maskirq(uint32_t mask)
{
	uint32_t old;
	__asm__ volatile (".insn r 0x0B, 6, 3, %0, %1, x0" : "=r"(old) : "r"(mask) : "memory");
	return old;
}

/* Sleep until an interrupt is pending (even a masked one), returns the pending mask */
static inline uint32_t picorv32_waitirq(void)
{
	uint32_t pending;
	__asm__ volatile (".insn r 0x0B, 4, 4, %0, x0, x0" : "=r"(pending) : : "memory");
	return pending;
}

/* Load the timer: irq 0 fires after 'cycles' clock cycles (0 = stop) */
static inline uint32_t picorv32_timer(uint32_t cycles)
{
	uint32_t old;
	__asm__ volatile (".insn r 0x0B, 6, 5, %0, %1, x0" : "=r"(old) : "r"(cycles) : "memory");
	return old;
}

static inline uint32_t picorv32_rdcycle(void)
{
	uint32_t c;
	__asm__ volatile ("rdcycle %0" : "=r"(c));
	return c;
}

#endif /* __ASSEMBLER__ */
#endif /* PICORV32_H */
