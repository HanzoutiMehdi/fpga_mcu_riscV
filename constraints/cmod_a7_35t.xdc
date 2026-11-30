## Digilent Cmod A7-35T (xc7a35tcpg236-1) - pins used by the PicoRV32 MCU
## Port names match the external ports of the block design (riscv_mcu_wrapper).

## 12 MHz clock
set_property -dict { PACKAGE_PIN L17 IOSTANDARD LVCMOS33 } [get_ports sysclk]
create_clock -name sysclk -period 83.333 -waveform {0 41.667} [get_ports sysclk]

## BTN0 = system reset (active high), released -> CPU boots from address 0
set_property -dict { PACKAGE_PIN A18 IOSTANDARD LVCMOS33 } [get_ports reset]

## LEDs (active high)
set_property -dict { PACKAGE_PIN A17 IOSTANDARD LVCMOS33 } [get_ports {led[0]}]
set_property -dict { PACKAGE_PIN C16 IOSTANDARD LVCMOS33 } [get_ports {led[1]}]

## RGB LED (active low): rgb[0]=blue, rgb[1]=green, rgb[2]=red
set_property -dict { PACKAGE_PIN B17 IOSTANDARD LVCMOS33 } [get_ports {rgb[0]}]
set_property -dict { PACKAGE_PIN B16 IOSTANDARD LVCMOS33 } [get_ports {rgb[1]}]
set_property -dict { PACKAGE_PIN C17 IOSTANDARD LVCMOS33 } [get_ports {rgb[2]}]

## USB-UART (FTDI): uart_tx = FPGA -> PC, uart_rx = PC -> FPGA
set_property -dict { PACKAGE_PIN J18 IOSTANDARD LVCMOS33 } [get_ports uart_tx]
set_property -dict { PACKAGE_PIN J17 IOSTANDARD LVCMOS33 } [get_ports uart_rx]

## Asynchronous inputs / slow outputs: no timing relationship to sysclk
set_false_path -from [get_ports {reset uart_rx}]
set_false_path -to   [get_ports {led[*] rgb[*] uart_tx}]

## Configuration
set_property CFGBVS VCCO [current_design]
set_property CONFIG_VOLTAGE 3.3 [current_design]
set_property BITSTREAM.GENERAL.COMPRESS TRUE [current_design]
set_property BITSTREAM.CONFIG.SPI_BUSWIDTH 4 [current_design]
set_property BITSTREAM.CONFIG.CONFIGRATE 33 [current_design]
set_property CONFIG_MODE SPIx4 [current_design]
