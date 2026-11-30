/* PicoRV32 MCU: everything (code, data, stack) in the 64 KB BRAM at 0x0.
 * _start must be at 0x0 (PROGADDR_RESET) and the IRQ entry at 0x10
 * (PROGADDR_IRQ), see src/start.S. */

OUTPUT_ARCH("riscv")
ENTRY(_start)

MEMORY
{
    RAM (rwx) : ORIGIN = 0x00000000, LENGTH = 64K
}

STACK_SIZE = 4K;

SECTIONS
{
    .text : {
        KEEP(*(.text.start))
        *(.text .text.*)
    } > RAM

    .rodata : ALIGN(4) {
        *(.rodata .rodata.* .srodata .srodata.*)
    } > RAM

    .data : ALIGN(4) {
        __global_pointer$ = . + 0x800;
        *(.data .data.* .sdata .sdata.*)
    } > RAM

    .bss (NOLOAD) : ALIGN(4) {
        __bss_start = .;
        *(.sbss .sbss.* .bss .bss.* COMMON)
        . = ALIGN(4);
        __bss_end = .;
    } > RAM

    .stack (NOLOAD) : ALIGN(16) {
        . += STACK_SIZE;
        __stack_top = .;
    } > RAM

    /DISCARD/ : { *(.comment) *(.riscv.attributes) *(.note .note.*) }
}

ASSERT(_start == 0x00000000, "_start must be at PROGADDR_RESET (0x0)")
