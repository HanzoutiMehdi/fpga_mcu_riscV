/* Minimal stand-in for the Vitis BSP header, so the repo's IP drivers
 * (NewIP.h, mRCC.h) compile unchanged on the PicoRV32 MCU. */
#ifndef XIL_TYPES_H
#define XIL_TYPES_H

#include <stdint.h>
#include <stddef.h>

typedef uint8_t  u8;
typedef uint16_t u16;
typedef uint32_t u32;
typedef uint64_t u64;
typedef int8_t   s8;
typedef int16_t  s16;
typedef int32_t  s32;
typedef uintptr_t UINTPTR;

#ifndef TRUE
#define TRUE  1
#define FALSE 0
#endif

#endif
