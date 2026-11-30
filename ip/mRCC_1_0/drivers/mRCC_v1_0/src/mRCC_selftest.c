
/***************************** Include Files *******************************/
#include "mRCC.h"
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
 * @param   baseaddr_p is the base address of the MRCCinstance to be worked on.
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
XStatus MRCC_Reg_SelfTest(void * baseaddr_p)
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

	if (MRCC_mReadReg(baseaddr, MRCC_ID_OFFSET) != MRCC_ID_VALUE) {
		xil_printf("Error: bad mRCC ID 0x%08x\n\r", MRCC_mReadReg(baseaddr, MRCC_ID_OFFSET));
		return XST_FAILURE;
	}

	/* Toggle the enable bit and restore it */
	write_loop_index = MRCC_mReadReg(baseaddr, MRCC_ENR_OFFSET);
	MRCC_mWriteReg(baseaddr, MRCC_ENR_OFFSET, write_loop_index ^ MRCC_NEWIP);
	read_loop_index = MRCC_mReadReg(baseaddr, MRCC_ENR_OFFSET);
	MRCC_mWriteReg(baseaddr, MRCC_ENR_OFFSET, write_loop_index);
	if (read_loop_index != (write_loop_index ^ MRCC_NEWIP)) {
		xil_printf("Error: ENR write/read failed\n\r");
		return XST_FAILURE;
	}

	xil_printf("   - mRCC ID and ENR write/read passed\n\n\r");

	return XST_SUCCESS;
}
