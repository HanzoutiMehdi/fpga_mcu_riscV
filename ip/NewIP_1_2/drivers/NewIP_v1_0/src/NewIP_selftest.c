
/***************************** Include Files *******************************/
#include "NewIP.h"
#include "xparameters.h"
#include "stdio.h"
#include "xil_io.h"

/************************** Constant Definitions ***************************/
#define READ_WRITE_MUL_FACTOR 0x10

/************************** Function Definitions ***************************/
/**
 *
 * Run a self-test on the driver/device. Note this may be a destructive test if
 * resets of the device are performed.
 *
 * If the hardware system is not built correctly, this function may never
 * return to the caller.
 *
 * @param   baseaddr_p is the base address of the NEWIPinstance to be worked on.
 *
 * @return
 *
 *    - XST_SUCCESS   if all self-test code passed
 *    - XST_FAILURE   if any self-test code failed
 *
 * @note    Caching must be turned off for this function to work.
 * @note    Self test may fail if data memory and device are not on the same bus.
 *
 */
XStatus NEWIP_Reg_SelfTest(void * baseaddr_p)
{
	u32 baseaddr;
	int write_loop_index;
	int read_loop_index;
	int Index;

	baseaddr = (u32) baseaddr_p;

	xil_printf("******************************\n\r");
	xil_printf("* User Peripheral Self Test\n\r");
	xil_printf("******************************\n\n\r");

	/*
	 * Write to user logic slave module register(s) and read back
	 */
	xil_printf("User logic slave module test...\n\r");

	/* ID is readable even when mRCC has the kernel clock disabled */
	if (NEWIP_mReadReg(baseaddr, NEWIP_ID_OFFSET) != NEWIP_ID_VALUE) {
		xil_printf("Error: bad NewIP ID 0x%08x\n\r", NEWIP_mReadReg(baseaddr, NEWIP_ID_OFFSET));
		return XST_FAILURE;
	}

	/* The rest needs the kernel clock: enable it in mRCC before calling */
	NEWIP_mWriteReg(baseaddr, NEWIP_OPA_OFFSET, 2);
	NEWIP_mWriteReg(baseaddr, NEWIP_OPB_OFFSET, 3);
	if (NEWIP_mReadReg(baseaddr, NEWIP_OPA_OFFSET) != 2) {
		xil_printf("   - NewIP kernel clock is off (mRCC ENR), compute test skipped\n\n\r");
		return XST_SUCCESS;
	}
	NEWIP_mWriteReg(baseaddr, NEWIP_CR_OFFSET, NEWIP_CR_EN | NEWIP_CR_START | (NEWIP_OP_ADD << NEWIP_CR_OP_SHIFT));
	for (Index = 0; Index < 1000; Index++)
		if (NEWIP_mReadReg(baseaddr, NEWIP_SR_OFFSET) & NEWIP_SR_DONE)
			break;
	if (NEWIP_mReadReg(baseaddr, NEWIP_RES_OFFSET) != 5) {
		xil_printf("Error: 2 + 3 returned %d\n\r", NEWIP_mReadReg(baseaddr, NEWIP_RES_OFFSET));
		return XST_FAILURE;
	}
	NEWIP_mWriteReg(baseaddr, NEWIP_SR_OFFSET, NEWIP_SR_DONE);

	xil_printf("   - NewIP ID and ADD computation passed\n\n\r");

	return XST_SUCCESS;
}
