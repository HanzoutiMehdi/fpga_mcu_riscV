
#ifndef MRCC_H
#define MRCC_H


/****************** Include Files ********************/
#include "xil_types.h"
#include "xstatus.h"

/* Register offsets */
#define MRCC_ENR_OFFSET        0x00   /* kernel clock enable       */
#define MRCC_RSTR_OFFSET       0x04   /* kernel reset (1 = held)   */
#define MRCC_ID_OFFSET         0x0C   /* read-only identification  */

/* ENR / RSTR bits */
#define MRCC_NEWIP             (1u << 0)

#define MRCC_ID_VALUE          0x52434301u

/* STM32-style helpers: read-modify-write of the enable / reset bits */
#define MRCC_ClkEnable(Base, Mask) 	MRCC_mWriteReg((Base), MRCC_ENR_OFFSET, MRCC_mReadReg((Base), MRCC_ENR_OFFSET) | (Mask))
#define MRCC_ClkDisable(Base, Mask) 	MRCC_mWriteReg((Base), MRCC_ENR_OFFSET, MRCC_mReadReg((Base), MRCC_ENR_OFFSET) & ~(Mask))
#define MRCC_ResetAssert(Base, Mask) 	MRCC_mWriteReg((Base), MRCC_RSTR_OFFSET, MRCC_mReadReg((Base), MRCC_RSTR_OFFSET) | (Mask))
#define MRCC_ResetRelease(Base, Mask) 	MRCC_mWriteReg((Base), MRCC_RSTR_OFFSET, MRCC_mReadReg((Base), MRCC_RSTR_OFFSET) & ~(Mask))


/**************************** Type Definitions *****************************/
/**
 *
 * Write a value to a MRCC register. A 32 bit write is performed.
 * If the component is implemented in a smaller width, only the least
 * significant data is written.
 *
 * @param   BaseAddress is the base address of the MRCCdevice.
 * @param   RegOffset is the register offset from the base to write to.
 * @param   Data is the data written to the register.
 *
 * @return  None.
 *
 * @note
 * C-style signature:
 * 	void MRCC_mWriteReg(u32 BaseAddress, unsigned RegOffset, u32 Data)
 *
 */
#define MRCC_mWriteReg(BaseAddress, RegOffset, Data) \
  	Xil_Out32((BaseAddress) + (RegOffset), (u32)(Data))

/**
 *
 * Read a value from a MRCC register. A 32 bit read is performed.
 * If the component is implemented in a smaller width, only the least
 * significant data is read from the register. The most significant data
 * will be read as 0.
 *
 * @param   BaseAddress is the base address of the MRCC device.
 * @param   RegOffset is the register offset from the base to write to.
 *
 * @return  Data is the data from the register.
 *
 * @note
 * C-style signature:
 * 	u32 MRCC_mReadReg(u32 BaseAddress, unsigned RegOffset)
 *
 */
#define MRCC_mReadReg(BaseAddress, RegOffset) \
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
 * @param   baseaddr_p is the base address of the MRCC instance to be worked on.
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
XStatus MRCC_Reg_SelfTest(void * baseaddr_p);

#endif // MRCC_H
