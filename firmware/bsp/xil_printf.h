#ifndef XIL_PRINTF_H
#define XIL_PRINTF_H

/* Polling console on axi_uartlite_0.
 * xil_printf supports %d %u %x %X %c %s %%, with optional '0' and width
 * (e.g. %08x). No floating point. */
void outbyte(char c);
int  inbyte_nonblock(void);   /* -1 if no character received */
char inbyte(void);
void xil_printf(const char *fmt, ...);

#endif
