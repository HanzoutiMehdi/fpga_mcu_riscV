/* Memory-mapped register access (all peripherals are uncached AXI slaves) */
#ifndef XIL_IO_H
#define XIL_IO_H

#include "xil_types.h"

static inline u32 Xil_In32(UINTPTR addr)
{
	return *(volatile u32 *)addr;
}

static inline void Xil_Out32(UINTPTR addr, u32 value)
{
	*(volatile u32 *)addr = value;
}

static inline u8 Xil_In8(UINTPTR addr)
{
	return *(volatile u8 *)addr;
}

static inline void Xil_Out8(UINTPTR addr, u8 value)
{
	*(volatile u8 *)addr = value;
}

#endif
