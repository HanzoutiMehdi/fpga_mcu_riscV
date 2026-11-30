/* Hardware parameters of riscvDesign (scripts/create_project.tcl).
 * Hand written: there is no Vitis-generated BSP for PicoRV32. Keep in sync
 * with the address map of the block design. */
#ifndef XPARAMETERS_H
#define XPARAMETERS_H

#define XPAR_CPU_CORE_CLOCK_FREQ_HZ   100000000u

#define XPAR_RAM_0_BASEADDR           0x00000000u
#define XPAR_RAM_0_SIZE               0x00010000u
#define XPAR_AXI_GPIO_0_BASEADDR      0x40000000u   /* ch1 led[1:0], ch2 rgb[2:0] active low */
#define XPAR_AXI_GPIO_CTRL_BASEADDR   0x40010000u   /* bit0 = CPU hold (JTAG loader only) */
#define XPAR_AXI_UARTLITE_0_BASEADDR  0x40600000u
#define XPAR_NEWIP_0_BASEADDR         0x44A00000u
#define XPAR_MRCC_0_BASEADDR          0x44A10000u

#define XPAR_UARTLITE_0_BAUDRATE      115200u

#endif
