# Create the Vivado project "riscv_mcu" for the Digilent Cmod A7-35T:
# a small microcontroller built around a PicoRV32 RISC-V core (instead of
# MicroBlaze), with the repo's own mRCC + NewIP peripherals.
#
#   vivado -mode batch -source riscvDesign/scripts/create_project.tcl
# or, from the Vivado Tcl console:
#   source <repo>/riscvDesign/scripts/create_project.tcl
#
# Result: riscvDesign/build/riscv_mcu/riscv_mcu.xpr (the build folder is not
# tracked in git: re-run this script to recreate the project).
#
# Memory map (CPU and JTAG-to-AXI master see the same map):
#   0x0000_0000  64K  program/data RAM (axi_bram_ctrl + rtl/rv32_ram.v)
#   0x4000_0000  64K  axi_gpio_0      ch1 led[1:0], ch2 rgb[2:0] (active low)
#   0x4001_0000  64K  axi_gpio_ctrl   ch1 bit0 = CPU hold in reset (JTAG loader)
#   0x4060_0000  64K  axi_uartlite_0  115200 8N1
#   0x44A0_0000  64K  NewIP_0
#   0x44A1_0000  64K  mRCC_0
# Interrupts: ext_irq[0] (cpu irq 3) = NewIP, ext_irq[1] (cpu irq 4) = UART

set script_dir [file dirname [file normalize [info script]]]
set top_dir    [file normalize [file join $script_dir ..]]
set ip_dir     [file join $top_dir ip]
set prj_name   riscv_mcu
set prj_dir    [file join $top_dir build $prj_name]
set bd_name    riscv_mcu
set part       xc7a35tcpg236-1

if {![file exists [file join $top_dir rtl picorv32.v]]} {
    error "riscvDesign/rtl/picorv32.v is missing, see riscvDesign/README.md (download step)"
}

create_project $prj_name $prj_dir -part $part -force
set_property target_language Verilog [current_project]
set_property simulator_language Mixed [current_project]
catch {set_property board_part digilentinc.com:cmod_a7-35t:part0:1.2 [current_project]}

# Our own IPs (packaged AXI4-Lite peripherals)
set_property ip_repo_paths [list \
    [file join $ip_dir NewIP_1_2] \
    [file join $ip_dir mRCC_1_0]] [current_project]
update_ip_catalog -rebuild

add_files -norecurse [list \
    [file join $top_dir rtl picorv32.v] \
    [file join $top_dir rtl rv32_cpu.v] \
    [file join $top_dir rtl rv32_ram.v]]
add_files -fileset constrs_1 -norecurse [file join $top_dir constraints cmod_a7_35t.xdc]
update_compile_order -fileset sources_1

# ---------------------------------------------------------------------------
# Block design
# ---------------------------------------------------------------------------
create_bd_design $bd_name

# External ports
create_bd_port -dir I -type clk -freq_hz 12000000 sysclk
create_bd_port -dir I -type rst reset
set_property CONFIG.POLARITY ACTIVE_HIGH [get_bd_ports reset]
create_bd_port -dir O -from 1 -to 0 led
create_bd_port -dir O -from 2 -to 0 rgb
create_bd_port -dir O uart_tx
create_bd_port -dir I uart_rx

# Clock: 12 MHz -> 100 MHz
set clk_wiz [create_bd_cell -type ip -vlnv xilinx.com:ip:clk_wiz clk_wiz_0]
set_property -dict [list \
    CONFIG.PRIM_SOURCE                 Single_ended_clock_capable_pin \
    CONFIG.PRIM_IN_FREQ                12.000 \
    CONFIG.CLKOUT1_REQUESTED_OUT_FREQ  100.000 \
    CONFIG.USE_LOCKED                  true \
    CONFIG.USE_RESET                   true \
    CONFIG.RESET_TYPE                  ACTIVE_HIGH \
    CONFIG.RESET_PORT                  reset] $clk_wiz

# Reset
# (ext_reset_in polarity follows the POLARITY of the "reset" port: active high)
set rst [create_bd_cell -type ip -vlnv xilinx.com:ip:proc_sys_reset rst_sys]

# CPU (module reference to rtl/rv32_cpu.v)
set cpu [create_bd_cell -type module -reference rv32_cpu cpu_0]
set_property CONFIG.NUM_EXT_IRQ 2 $cpu

# JTAG-to-AXI master: lets Vivado Hardware Manager load firmware into RAM
set jtag [create_bd_cell -type ip -vlnv xilinx.com:ip:jtag_axi jtag_axi_0]
set_property -dict [list CONFIG.PROTOCOL 0 CONFIG.M_AXI_DATA_WIDTH 32 CONFIG.M_AXI_ADDR_WIDTH 32] $jtag

# Program / data memory: 64 KB BRAM
set bram_ctrl [create_bd_cell -type ip -vlnv xilinx.com:ip:axi_bram_ctrl axi_bram_ctrl_0]
set_property -dict [list CONFIG.SINGLE_PORT_BRAM 1 CONFIG.PROTOCOL AXI4 CONFIG.DATA_WIDTH 32] $bram_ctrl
# (module reference to rtl/rv32_ram.v, firmware image set by bake_firmware.tcl)
set bram [create_bd_cell -type module -reference rv32_ram ram_0]
connect_bd_intf_net [get_bd_intf_pins axi_bram_ctrl_0/BRAM_PORTA] [get_bd_intf_pins ram_0/BRAM_PORTA]

# Peripherals
set uart [create_bd_cell -type ip -vlnv xilinx.com:ip:axi_uartlite axi_uartlite_0]
set_property -dict [list CONFIG.C_BAUDRATE 115200] $uart

set gpio [create_bd_cell -type ip -vlnv xilinx.com:ip:axi_gpio axi_gpio_0]
set_property -dict [list \
    CONFIG.C_IS_DUAL 1 \
    CONFIG.C_GPIO_WIDTH 2  CONFIG.C_ALL_OUTPUTS 1   CONFIG.C_DOUT_DEFAULT   0x00000000 \
    CONFIG.C_GPIO2_WIDTH 3 CONFIG.C_ALL_OUTPUTS_2 1 CONFIG.C_DOUT_DEFAULT_2 0x00000007] $gpio

set gpio_ctrl [create_bd_cell -type ip -vlnv xilinx.com:ip:axi_gpio axi_gpio_ctrl]
set_property -dict [list CONFIG.C_GPIO_WIDTH 1 CONFIG.C_ALL_OUTPUTS 1 CONFIG.C_DOUT_DEFAULT 0x00000000] $gpio_ctrl

set mrcc  [create_bd_cell -type ip -vlnv user.org:user:mRCC  mRCC_0]
set newip [create_bd_cell -type ip -vlnv user.org:user:NewIP NewIP_0]

set irq_cat [create_bd_cell -type ip -vlnv xilinx.com:ip:xlconcat irq_concat]
set_property CONFIG.NUM_PORTS 2 $irq_cat

# Interconnect: 2 masters (CPU, JTAG) -> 6 slaves
set ic [create_bd_cell -type ip -vlnv xilinx.com:ip:axi_interconnect axi_ic]
set_property -dict [list CONFIG.NUM_SI 2 CONFIG.NUM_MI 6] $ic

connect_bd_intf_net [get_bd_intf_pins cpu_0/M_AXI]      [get_bd_intf_pins axi_ic/S00_AXI]
connect_bd_intf_net [get_bd_intf_pins jtag_axi_0/M_AXI] [get_bd_intf_pins axi_ic/S01_AXI]
connect_bd_intf_net [get_bd_intf_pins axi_ic/M00_AXI] [get_bd_intf_pins axi_bram_ctrl_0/S_AXI]
connect_bd_intf_net [get_bd_intf_pins axi_ic/M01_AXI] [get_bd_intf_pins axi_gpio_0/S_AXI]
connect_bd_intf_net [get_bd_intf_pins axi_ic/M02_AXI] [get_bd_intf_pins axi_gpio_ctrl/S_AXI]
connect_bd_intf_net [get_bd_intf_pins axi_ic/M03_AXI] [get_bd_intf_pins axi_uartlite_0/S_AXI]
connect_bd_intf_net [get_bd_intf_pins axi_ic/M04_AXI] [get_bd_intf_pins NewIP_0/S00_AXI]
connect_bd_intf_net [get_bd_intf_pins axi_ic/M05_AXI] [get_bd_intf_pins mRCC_0/S00_AXI]

# Clock / reset nets
connect_bd_net [get_bd_ports sysclk] [get_bd_pins clk_wiz_0/clk_in1]
connect_bd_net [get_bd_ports reset]  [get_bd_pins clk_wiz_0/reset] [get_bd_pins rst_sys/ext_reset_in]
connect_bd_net [get_bd_pins clk_wiz_0/locked] [get_bd_pins rst_sys/dcm_locked]

set clk_pins [concat \
    [get_bd_pins clk_wiz_0/clk_out1] \
    [get_bd_pins rst_sys/slowest_sync_clk] \
    [get_bd_pins cpu_0/clk] \
    [get_bd_pins jtag_axi_0/aclk] \
    [get_bd_pins axi_bram_ctrl_0/s_axi_aclk] \
    [get_bd_pins axi_uartlite_0/s_axi_aclk] \
    [get_bd_pins axi_gpio_0/s_axi_aclk] \
    [get_bd_pins axi_gpio_ctrl/s_axi_aclk] \
    [get_bd_pins mRCC_0/s00_axi_aclk] \
    [get_bd_pins NewIP_0/s00_axi_aclk] \
    [get_bd_pins -filter {TYPE == clk} axi_ic/*]]
connect_bd_net {*}$clk_pins

connect_bd_net [get_bd_pins rst_sys/interconnect_aresetn] [get_bd_pins axi_ic/ARESETN]
set rstn_pins [concat \
    [get_bd_pins rst_sys/peripheral_aresetn] \
    [get_bd_pins cpu_0/resetn] \
    [get_bd_pins jtag_axi_0/aresetn] \
    [get_bd_pins axi_bram_ctrl_0/s_axi_aresetn] \
    [get_bd_pins axi_uartlite_0/s_axi_aresetn] \
    [get_bd_pins axi_gpio_0/s_axi_aresetn] \
    [get_bd_pins axi_gpio_ctrl/s_axi_aresetn] \
    [get_bd_pins mRCC_0/s00_axi_aresetn] \
    [get_bd_pins NewIP_0/s00_axi_aresetn] \
    [get_bd_pins -filter {TYPE == rst && NAME != ARESETN} axi_ic/*]]
connect_bd_net {*}$rstn_pins

# mRCC -> NewIP kernel clock enable / reset (STM32 RCC style)
connect_bd_net [get_bd_pins mRCC_0/ip_clk_en] [get_bd_pins NewIP_0/ip_clk_en]
connect_bd_net [get_bd_pins mRCC_0/ip_rst]    [get_bd_pins NewIP_0/ip_rst]

# Interrupts
connect_bd_net [get_bd_pins NewIP_0/irq]              [get_bd_pins irq_concat/In0]
connect_bd_net [get_bd_pins axi_uartlite_0/interrupt] [get_bd_pins irq_concat/In1]
connect_bd_net [get_bd_pins irq_concat/dout]          [get_bd_pins cpu_0/ext_irq]

# JTAG loader: hold the CPU in reset while the RAM is rewritten
connect_bd_net [get_bd_pins axi_gpio_ctrl/gpio_io_o] [get_bd_pins cpu_0/cpu_hold]

# Board I/O
connect_bd_net [get_bd_pins axi_gpio_0/gpio_io_o]  [get_bd_ports led]
connect_bd_net [get_bd_pins axi_gpio_0/gpio2_io_o] [get_bd_ports rgb]
connect_bd_net [get_bd_pins axi_uartlite_0/tx] [get_bd_ports uart_tx]
connect_bd_net [get_bd_ports uart_rx] [get_bd_pins axi_uartlite_0/rx]

# Address map (identical for both masters)
set segs [list \
    axi_bram_ctrl_0/S_AXI/Mem0   0x00000000 \
    axi_gpio_0/S_AXI/Reg         0x40000000 \
    axi_gpio_ctrl/S_AXI/Reg      0x40010000 \
    axi_uartlite_0/S_AXI/Reg     0x40600000 \
    NewIP_0/S00_AXI/S00_AXI_reg  0x44A00000 \
    mRCC_0/S00_AXI/S00_AXI_reg   0x44A10000]
foreach space [list [get_bd_addr_spaces cpu_0/M_AXI] [get_bd_addr_spaces jtag_axi_0/Data]] {
    foreach {seg offset} $segs {
        assign_bd_address -offset $offset -range 64K -target_address_space $space [get_bd_addr_segs $seg]
    }
}

regenerate_bd_layout
validate_bd_design
save_bd_design

# HDL wrapper as top
set bd_file [get_files $bd_name.bd]
set wrapper [make_wrapper -files $bd_file -top]
add_files -norecurse $wrapper
set_property top ${bd_name}_wrapper [current_fileset]
update_compile_order -fileset sources_1

# Optional: bake a firmware image into the RAM (standalone boot without JTAG)
if {[file exists [file join $top_dir firmware build firmware.bin]]} {
    set argv {}
    source [file join $script_dir bake_firmware.tcl]
}

generate_target all $bd_file
puts "INFO: project created: $prj_dir/$prj_name.xpr"
