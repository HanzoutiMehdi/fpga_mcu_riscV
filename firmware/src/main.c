/*
 * PicoRV32 MCU demo (Cmod A7-35T)
 *
 *   - console on axi_uartlite_0, 115200 8N1
 *   - LED0/LED1 count from the PicoRV32 timer interrupt (4 Hz)
 *   - mRCC enables / resets the NewIP kernel (STM32 RCC style)
 *   - NewIP computations, completion signalled by the NewIP interrupt (irq 3)
 *   - press 'r' to run the computations again, any other key changes the RGB LED
 */
#include "xparameters.h"
#include "xil_io.h"
#include "xil_printf.h"
#include "picorv32.h"
#include "mRCC.h"
#include "NewIP.h"

#define RCC_BASE    XPAR_MRCC_0_BASEADDR
#define NEWIP_BASE  XPAR_NEWIP_0_BASEADDR
#define GPIO_BASE   XPAR_AXI_GPIO_0_BASEADDR
#define GPIO_DATA   0x0     /* channel 1: led[1:0] */
#define GPIO_DATA2  0x8     /* channel 2: rgb[2:0], active low */

#define TIMER_PERIOD  (XPAR_CPU_CORE_CLOCK_FREQ_HZ / 4)

static volatile u32 ticks;
static volatile int newip_done;
static volatile u32 newip_res;
static volatile u32 newip_sr;

/* Called from start.S with interrupts disabled. irqs = interrupts to service. */
void irq_handler(u32 irqs, u32 pc)
{
	if (irqs & (1u << IRQ_TIMER)) {
		ticks++;
		Xil_Out32(GPIO_BASE + GPIO_DATA, ticks & 3);
		picorv32_timer(TIMER_PERIOD);
	}

	if (irqs & (1u << IRQ_NEWIP)) {
		newip_res = NEWIP_mReadReg(NEWIP_BASE, NEWIP_RES_OFFSET);
		newip_sr  = NEWIP_mReadReg(NEWIP_BASE, NEWIP_SR_OFFSET);
		/* write-1-to-clear DONE/DZ: drops the (level) interrupt line */
		NEWIP_mWriteReg(NEWIP_BASE, NEWIP_SR_OFFSET, NEWIP_SR_DONE | NEWIP_SR_DZ);
		newip_done = 1;
	}

	if (irqs & ((1u << IRQ_EBREAK) | (1u << IRQ_BUSERR))) {
		xil_printf("\r\n*** %s, return address 0x%08x ***\r\n",
		           (irqs & (1u << IRQ_BUSERR)) ? "bus error / misaligned access"
		                                       : "ebreak / ecall / illegal instruction",
		           pc);
		for (;;)
			;
	}
}

static int newip_compute(u32 op, u32 a, u32 b, u32 *res, u32 *sr, u32 *cycles)
{
	u32 t0, timeout = 1000000;

	newip_done = 0;
	NEWIP_mWriteReg(NEWIP_BASE, NEWIP_OPA_OFFSET, a);
	NEWIP_mWriteReg(NEWIP_BASE, NEWIP_OPB_OFFSET, b);
	t0 = picorv32_rdcycle();
	NEWIP_mWriteReg(NEWIP_BASE, NEWIP_CR_OFFSET,
	                NEWIP_CR_EN | NEWIP_CR_IE | NEWIP_CR_START | (op << NEWIP_CR_OP_SHIFT));

	while (!newip_done)
		if (--timeout == 0)
			return -1;

	*cycles = picorv32_rdcycle() - t0;
	*res = newip_res;
	*sr  = newip_sr;
	return 0;
}

static void run_newip_tests(void)
{
	static const char *op_name[] = { "+", "-", "*", "/" };
	static const u32 tests[][3] = {
		{ NEWIP_OP_ADD, 100, 23 },
		{ NEWIP_OP_SUB, 5, 7 },
		{ NEWIP_OP_MUL, 12345, 678 },
		{ NEWIP_OP_DIV, 1000000, 7 },
		{ NEWIP_OP_DIV, 5, 0 },
	};
	u32 res, sr, cycles;
	unsigned i;

	/* Kernel clock off: NewIP registers read 0 (except ID), bus does not hang */
	xil_printf("clock off: OPA reads 0x%08x\r\n", NEWIP_mReadReg(NEWIP_BASE, NEWIP_OPA_OFFSET));

	MRCC_ClkEnable(RCC_BASE, MRCC_NEWIP);
	MRCC_ResetAssert(RCC_BASE, MRCC_NEWIP);
	MRCC_ResetRelease(RCC_BASE, MRCC_NEWIP);

	for (i = 0; i < sizeof(tests) / sizeof(tests[0]); i++) {
		if (newip_compute(tests[i][0], tests[i][1], tests[i][2], &res, &sr, &cycles)) {
			xil_printf("NewIP timeout (no interrupt)\r\n");
			break;
		}
		xil_printf("%u %s %u = %d (0x%08x)  SR=0x%x  %u cycles\r\n",
		           tests[i][1], op_name[tests[i][0]], tests[i][2], res, res, sr, cycles);
	}

	xil_printf("computations: %u\r\n", NEWIP_mReadReg(NEWIP_BASE, NEWIP_CNT_OFFSET));
	MRCC_ClkDisable(RCC_BASE, MRCC_NEWIP);
	xil_printf("clock off again: CNT reads %u\r\n\r\n",
	           NEWIP_mReadReg(NEWIP_BASE, NEWIP_CNT_OFFSET));
}

int main(void)
{
	u32 rgb = 0;
	int c;

	xil_printf("\r\n=== pppppp  ===\r\n");
	xil_printf("\r\n=== PicoRV32 MCU on Cmod A7-35T ===\r\n");
	xil_printf("mRCC ID 0x%08x, NewIP ID 0x%08x\r\n",
	           MRCC_mReadReg(RCC_BASE, MRCC_ID_OFFSET),
	           NEWIP_mReadReg(NEWIP_BASE, NEWIP_ID_OFFSET));

	/* Enable timer, traps and NewIP interrupts (mask bit = 1 means disabled) */
	picorv32_maskirq(~((1u << IRQ_TIMER) | (1u << IRQ_EBREAK) |
	                   (1u << IRQ_BUSERR) | (1u << IRQ_NEWIP)));
	picorv32_timer(TIMER_PERIOD);

	run_newip_tests();
	xil_printf("'r' = run again, other keys = change RGB LED\r\n");

	for (;;) {
		c = inbyte_nonblock();
		if (c < 0)
			continue;
		if (c == 'r') {
			run_newip_tests();
		} else {
			rgb = (rgb + 1) & 7;
			Xil_Out32(GPIO_BASE + GPIO_DATA2, ~rgb & 7);
			xil_printf("RGB = %c%c%c  (uptime %u s)\r\n",
			           (rgb & 4) ? 'R' : '-', (rgb & 2) ? 'G' : '-', (rgb & 1) ? 'B' : '-',
			           ticks / 4);
		}
	}
}
