
#ifndef NEWIP_H
#define NEWIP_H


/****************** Include Files ********************/
#include "xil_types.h"
#include "xstatus.h"

/* Register offsets */
#define NEWIP_CR_OFFSET        0x00   /* control                          */
#define NEWIP_OPA_OFFSET       0x04   /* operand A                        */
#define NEWIP_OPB_OFFSET       0x08   /* operand B                        */
#define NEWIP_RES_OFFSET       0x0C   /* result (read-only)               */
#define NEWIP_SR_OFFSET        0x10   /* status                           */
#define NEWIP_ID_OFFSET        0x14   /* identification, always readable  */
#define NEWIP_CNT_OFFSET       0x18   /* completed computations           */

/* CR bits */
#define NEWIP_CR_EN            (1u << 0)
#define NEWIP_CR_OP_SHIFT      1
#define NEWIP_CR_OP_MASK       (3u << NEWIP_CR_OP_SHIFT)
#define NEWIP_CR_START         (1u << 3)   /* write 1 to start, reads 1 while busy */
#define NEWIP_CR_IE            (1u << 4)

#define NEWIP_OP_ADD           0u
#define NEWIP_OP_SUB           1u
#define NEWIP_OP_MUL           2u
#define NEWIP_OP_DIV           3u

/* SR bits: DONE and DZ are write-1-to-clear, writing DONE clears the irq */
#define NEWIP_SR_DONE          (1u << 0)
#define NEWIP_SR_DZ            (1u << 1)
#define NEWIP_SR_BUSY          (1u << 2)

#define NEWIP_ID_VALUE         0x55000200u

/* Note: while the mRCC kernel clock is off, writes are ignored and every
 * register except ID reads 0. */


/**************************** Type Definitions *****************************/
/**
 *
 * Write a value to a NEWIP register. A 32 bit write is performed.
 * If the component is implemented in a smaller width, only the least
 * significant data is written.
 *
 * @param   BaseAddress is the base address of the NEWIPdevice.
 * @param   RegOffset is the register offset from the base to write to.
 * @param   Data is the data written to the register.
 *
 * @return  None.
 *
 * @note
 * C-style signature:
 * 	void NEWIP_mWriteReg(u32 BaseAddress, unsigned RegOffset, u32 Data)
 *
 */
#define NEWIP_mWriteReg(BaseAddress, RegOffset, Data) \
  	Xil_Out32((BaseAddress) + (RegOffset), (u32)(Data))

/**
 *
 * Read a value from a NEWIP register. A 32 bit read is performed.
 * If the component is implemented in a smaller width, only the least
 * significant data is read from the register. The most significant data
 * will be read as 0.
 *
 * @param   BaseAddress is the base address of the NEWIP device.
 * @param   RegOffset is the register offset from the base to write to.
 *
 * @return  Data is the data from the register.
 *
 * @note
 * C-style signature:
 * 	u32 NEWIP_mReadReg(u32 BaseAddress, unsigned RegOffset)
 *
 */
#define NEWIP_mReadReg(BaseAddress, RegOffset) \
    Xil_In32((BaseAddress) + (RegOffset))

/************************** Function Prototypes ****************************/
/**
 *
 * Run a self-test on the driver/device. Note this may be a destructive test if
 * resets of the device are performed.
 *
 * If the hardware system is not built correctly, this function may never
 * return to the caller.
 *
 * @param   baseaddr_p is the base address of the NEWIP instance to be worked on.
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
XStatus NEWIP_Reg_SelfTest(void * baseaddr_p);

#endif // NEWIP_H
