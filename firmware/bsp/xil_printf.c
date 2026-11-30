#include <stdarg.h>
#include "xparameters.h"
#include "xil_io.h"
#include "xil_printf.h"

/* axi_uartlite registers */
#define UART_RX     (XPAR_AXI_UARTLITE_0_BASEADDR + 0x0)
#define UART_TX     (XPAR_AXI_UARTLITE_0_BASEADDR + 0x4)
#define UART_STAT   (XPAR_AXI_UARTLITE_0_BASEADDR + 0x8)
#define STAT_RX_VALID  (1u << 0)
#define STAT_TX_FULL   (1u << 3)

void outbyte(char c)
{
	while (Xil_In32(UART_STAT) & STAT_TX_FULL)
		;
	Xil_Out32(UART_TX, (u8)c);
}

int inbyte_nonblock(void)
{
	if (Xil_In32(UART_STAT) & STAT_RX_VALID)
		return (int)(Xil_In32(UART_RX) & 0xFF);
	return -1;
}

char inbyte(void)
{
	int c;
	while ((c = inbyte_nonblock()) < 0)
		;
	return (char)c;
}

static void put_uint(u32 v, unsigned base, int upper, int width, char pad)
{
	char buf[12];
	const char *digits = upper ? "0123456789ABCDEF" : "0123456789abcdef";
	int n = 0;

	do {
		buf[n++] = digits[v % base];
		v /= base;
	} while (v);
	while (n < width--)
		outbyte(pad);
	while (n)
		outbyte(buf[--n]);
}

void xil_printf(const char *fmt, ...)
{
	va_list ap;
	va_start(ap, fmt);

	for (; *fmt; fmt++) {
		if (*fmt != '%') {
			outbyte(*fmt);
			continue;
		}
		fmt++;
		char pad = ' ';
		int width = 0;
		if (*fmt == '0') {
			pad = '0';
			fmt++;
		}
		while (*fmt >= '0' && *fmt <= '9')
			width = width * 10 + (*fmt++ - '0');
		if (*fmt == 'l')
			fmt++;

		switch (*fmt) {
		case 'd': {
			s32 v = va_arg(ap, s32);
			if (v < 0) {
				outbyte('-');
				v = -v;
				if (width)
					width--;
			}
			put_uint((u32)v, 10, 0, width, pad);
			break;
		}
		case 'u': put_uint(va_arg(ap, u32), 10, 0, width, pad); break;
		case 'x': put_uint(va_arg(ap, u32), 16, 0, width, pad); break;
		case 'X': put_uint(va_arg(ap, u32), 16, 1, width, pad); break;
		case 'c': outbyte((char)va_arg(ap, int)); break;
		case 's': {
			const char *s = va_arg(ap, const char *);
			while (*s)
				outbyte(*s++);
			break;
		}
		case '%': outbyte('%'); break;
		case '\0': fmt--; break;
		default: outbyte('%'); outbyte(*fmt); break;
		}
	}
	va_end(ap);
}
