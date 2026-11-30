# Bare-metal firmware for the PicoRV32 MCU (riscvDesign), built with the RISC-V
# GCC that ships with Vitis. Works from PowerShell/cmd (Vitis make) or bash.
#
#   make                 build build/firmware.elf / .bin / .lst
#   make load            load into the board over JTAG and run (Vivado)
#   make clean
#
# Override the install path if needed:  make XILINX_VITIS=C:/Xilinx/2026.1/Vitis

XILINX_VITIS ?= D:/AMDDesignTools/2026.1/Vitis
XILINX_VIVADO ?= $(XILINX_VITIS)/../Vivado

ifeq ($(OS),Windows_NT)
  export PATH := $(XILINX_VITIS)/gnu/riscv/nt/bin;$(XILINX_VITIS)/gnuwin/bin;$(PATH)
  VIVADO := $(XILINX_VIVADO)/bin/vivado.bat
else
  export PATH := $(XILINX_VITIS)/gnu/riscv/lin/riscv64-unknown-elf/bin:$(PATH)
  VIVADO := $(XILINX_VIVADO)/bin/vivado
endif

CROSS   := riscv64-unknown-elf-
CC      := $(CROSS)gcc
OBJCOPY := $(CROSS)objcopy
OBJDUMP := $(CROSS)objdump
SIZE    := $(CROSS)size

IP      := ../ip
DRIVERS := $(IP)/NewIP_1_2/drivers/NewIP_v1_0/src $(IP)/mRCC_1_0/drivers/mRCC_v1_0/src

BUILD   := build
TARGET  := $(BUILD)/firmware
SRCS    := src/start.S src/main.c bsp/xil_printf.c
OBJS    := $(patsubst %,$(BUILD)/%.o,$(basename $(notdir $(SRCS))))

# PicoRV32 is configured as RV32IMC (rtl/rv32_cpu.v); zicsr for rdcycle
ARCH    := -march=rv32imc_zicsr -mabi=ilp32
CFLAGS  := $(ARCH) -Os -g -std=gnu11 -ffreestanding -fno-builtin-printf \
           -ffunction-sections -fdata-sections -Wall -Wextra \
           -Isrc -Ibsp $(addprefix -I,$(DRIVERS))
LDFLAGS := $(ARCH) -nostartfiles -nostdlib -T link.ld -Wl,--gc-sections \
           -Wl,-Map=$(TARGET).map -Wl,--no-warn-rwx-segments -Wl,--build-id=none

vpath %.c src bsp
vpath %.S src

all: $(TARGET).bin $(TARGET).lst
	$(SIZE) $(TARGET).elf

$(BUILD)/.dir:
	mkdir.exe -p $(BUILD) || mkdir -p $(BUILD)
	echo > $@

$(BUILD)/%.o: %.c $(wildcard src/*.h bsp/*.h) | $(BUILD)/.dir
	$(CC) $(CFLAGS) -c $< -o $@

$(BUILD)/%.o: %.S | $(BUILD)/.dir
	$(CC) $(CFLAGS) -c $< -o $@

$(TARGET).elf: $(OBJS) link.ld
	$(CC) $(LDFLAGS) $(OBJS) -lgcc -o $@

$(TARGET).bin: $(TARGET).elf
	$(OBJCOPY) -O binary $< $@

$(TARGET).lst: $(TARGET).elf
	$(OBJDUMP) -d -S $< > $@

load: $(TARGET).bin
	"$(VIVADO)" -mode batch -nojournal -nolog -notrace -source ../scripts/load_firmware.tcl -tclargs $(TARGET).bin

clean:
	rm.exe -rf $(BUILD) || rm -rf $(BUILD)

.PHONY: all load clean
