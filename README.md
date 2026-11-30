# riscvDesign: PicoRV32 RISC-V microcontroller on the Cmod A7-35T

This project is the RISC-V counterpart of `mcuDesign`. It uses the same board
(Digilent Cmod A7-35T, `xc7a35tcpg236-1`) and the same `mRCC` + `NewIP`
peripherals. The MicroBlaze is replaced by a **PicoRV32** core (RV32IMC, a
CPU core only). Everything else around it is built in the block design.

```
 12 MHz ─ clk_wiz (100 MHz) ─ proc_sys_reset
                                                   ┌─ axi_bram_ctrl ─ rv32_ram 64K 0x0000_0000
 cpu_0 (PicoRV32, rtl/rv32_cpu.v) ─ M_AXI ─┐       ├─ axi_gpio_0   led/rgb         0x4000_0000
                                           ├ axi_ic┼─ axi_gpio_ctrl (CPU hold)     0x4001_0000
 jtag_axi_0 (firmware loader) ─────────────┘       ├─ axi_uartlite 115200          0x4060_0000
                                                   ├─ NewIP_0                      0x44A0_0000
                                                   └─ mRCC_0 ── ip_clk_en/ip_rst ─▶ NewIP_0
                                                                                   0x44A1_0000
 IRQ: NewIP_0/irq → cpu irq 3, axi_uartlite/interrupt → cpu irq 4 (PicoRV32 timer = irq 0)
```

| Folder          | Contents |
|-----------------|----------|
| `rtl/`          | `picorv32.v` (upstream core, ISC license in the file header), `rv32_cpu.v` (CPU wrapper), `rv32_ram.v` (64 KB BRAM, firmware image via `$readmemh`); both are module references in the BD |
| `constraints/`  | Cmod A7-35T pins: clock, BTN0 = reset, 2 LEDs, RGB LED, USB-UART |
| `scripts/`      | `create_project.tcl`, `build_bitstream.tcl`, `load_firmware.tcl`, `bake_firmware.tcl`, `simulate.tcl` |
| `firmware/`     | Bare-metal C firmware: Makefile, linker script, startup/IRQ code, mini BSP |
| `sim/`          | System testbench (whole MCU running the firmware, UART decoded in simulation) |
| `build/`        | Generated Vivado project and bitstream (not in git) |

## 0. One-time setup: get the PicoRV32 core

```powershell
Invoke-WebRequest https://raw.githubusercontent.com/YosysHQ/picorv32/ef203c2b0a3fb793280f5114941416c425c5b461/picorv32.v -OutFile rtl\picorv32.v
```

## 1. Create the Vivado project

```powershell
D:\AMDDesignTools\2026.1\Vivado\bin\vivado.bat -mode batch -source scripts\create_project.tcl
```

This creates `build/riscv_mcu/riscv_mcu.xpr`, which you can open in
the Vivado GUI. The IP repository points to `ip/NewIP_1_2` and
`ip/mRCC_1_0`, copied from the MicroBlaze project (fpga_customMCU), so
changes to those IPs show up here after *Upgrade IP*.

## 2. Build the bitstream

```powershell
D:\AMDDesignTools\2026.1\Vivado\bin\vivado.bat -mode batch -source scripts\build_bitstream.tcl
```

Output: `build/riscv_mcu.bit` (and `.ltx`).

## 3. Firmware (Vitis)

Vitis cannot generate a platform or BSP for PicoRV32. It only does that for
AMD processors (MicroBlaze, MicroBlaze V, Arm), so the firmware is a Makefile
project. It is built with the RISC-V GCC that ships with Vitis
(`Vitis/gnu/riscv`). In Vitis: **File → Open Folder → `firmware`**,
then **Terminal → Run Build Task** (`.vscode/tasks.json`: *Build firmware*,
*Load firmware (JTAG)*). From a shell:

```powershell
cd firmware; D:\AMDDesignTools\2026.1\Vitis\gnuwin\bin\make.exe
```

`bsp/` contains small stand-ins for `xil_types.h`, `xil_io.h`, `xil_printf.h`
and `xparameters.h`. The `NewIP.h` / `mRCC.h` drivers from the IP folders
compile unchanged, and code written for the MicroBlaze project (such as
`sw/newip_demo.c` in fpga_customMCU) ports with only the `XPAR_` names changing.

PicoRV32 interrupts are not the standard RISC-V CSRs. The core jumps to
`0x10` and uses its custom instructions (`maskirq`, `retirq`, `timer`, ...),
wrapped in `src/picorv32.h`. Write your handler in `irq_handler()` in
`main.c`. Mask bit = 1 means the interrupt is disabled.

## 4. Load and run the firmware

Open a serial terminal on the Cmod A7 COM port (115200 8N1), then:

```powershell
cd firmware; D:\AMDDesignTools\2026.1\Vitis\gnuwin\bin\make.exe load
```

`scripts/load_firmware.tcl` programs the FPGA if needed and holds the CPU in
reset (via `axi_gpio_ctrl`). It then writes `firmware.bin` into the RAM
through the JTAG-to-AXI master, verifies it, and releases the CPU. You only
need the USB cable. Expected output:

```
=== PicoRV32 MCU on Cmod A7-35T ===
mRCC ID 0x52434301, NewIP ID 0x55000200
clock off: OPA reads 0x00000000
100 + 23 = 123 (0x0000007b)  SR=0x1  ... cycles
...
```

LED0/LED1 count at 4 Hz (timer interrupt). Press `r` to rerun the NewIP
tests, or any other key to change the RGB LED. BTN0 resets the whole MCU.

**Standalone boot** (no JTAG, or from the SPI flash): run
`scripts/bake_firmware.tcl`. It converts `firmware.bin` to `build/firmware.mem`
and sets it as `INIT_FILE` of `ram_0` (`rtl/rv32_ram.v`). Then rebuild the
bitstream. `create_project.tcl` does this automatically if the firmware is
already built. (`blk_mem_gen` is not used because Vivado resets its COE file
when the BRAM controller parameters propagate.)

## 5. Simulation

```powershell
D:\AMDDesignTools\2026.1\Vivado\bin\vivado.bat -mode batch -source scripts\simulate.tcl
```

This simulates the whole block design for 30 ms with the firmware baked in
(about 4 minutes). The UART output is printed in the log, and the run ends
with `TEST PASSED` when the NewIP ADD result arrives over the UART:

```
=== PicoRV32 MCU on Cmod A7-35T ===
mRCC ID 0x52434301, NewIP ID 0x55000200
clock off: OPA reads 0x00000000
100 + 23 = 123 (0x0000007b)  SR=0x1  1028 cycles
5 - 7 = -2 (0xfffffffe)  SR=0x1  1028 cycles
12345 * 678 = 8369910 (0x007fb6f6)  SR=0x1  1028 cycles
1000000 / 7 = 142857 (0x00022e09)  SR=0x1  1081 cycles
...
TEST PASSED: NewIP ADD result received through UART
```

## Notes

* UART pins (checked on the board): J18 = FPGA TX (`uart_tx`), J17 = FPGA RX.
* Core options (MUL/DIV, compressed ISA, barrel shifter) are set in
  `rtl/rv32_cpu.v`. If you change the ISA, change `ARCH` in `firmware/Makefile` to match.
* Performance: PicoRV32 has no cache and fetches every instruction over the
  AXI interconnect (about 10 cycles per instruction at 100 MHz). The ~1000
  cycles per NewIP operation are mostly interrupt entry/exit. Connecting the
  core's native memory port directly to a BRAM would make it several times faster.
* There is no on-chip debugger (no GDB stepping as with MicroBlaze). Debug
  with the UART, the trap message printed by `irq_handler`, or an ILA in the BD.
