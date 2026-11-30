# Bake firmware/build/firmware.bin into the program RAM so the board boots the
# firmware by itself after configuration (no JTAG load needed, also works from
# the SPI flash). Also used by simulate.tcl. Rebuild the bitstream afterwards
# (build_bitstream.tcl).
#
#   vivado -mode batch -source riscvDesign/scripts/bake_firmware.tcl [-tclargs file.bin]
# (create_project.tcl also sources it when firmware.bin already exists)

set script_dir [file dirname [file normalize [info script]]]
set top_dir    [file normalize [file join $script_dir ..]]
set bin_file   [file join $top_dir firmware build firmware.bin]
if {[info exists argv] && [llength $argv] && [file extension [lindex $argv 0]] eq ".bin"} {
    set bin_file [file normalize [lindex $argv 0]]
}
set mem_file   [file join $top_dir build firmware.mem]

if {![file exists $bin_file]} {
    error "$bin_file not found: build the firmware first (make -C riscvDesign/firmware)"
}

# .bin (little endian) -> $readmemh image (one 32-bit word per line)
set fh [open $bin_file rb]
set raw [read $fh]
close $fh
while {[string length $raw] % 4} { append raw "\x00" }
if {[string length $raw] > 0x10000} { error "firmware larger than the 64 KB RAM" }
binary scan $raw iu* words
file mkdir [file dirname $mem_file]
set fh [open $mem_file w]
puts $fh [join [lmap w $words {format %08x $w}] "\n"]
close $fh

if {[current_project -quiet] eq ""} {
    open_project [file join $top_dir build riscv_mcu riscv_mcu.xpr]
}
if {[current_bd_design -quiet] eq ""} {
    open_bd_design [get_files riscv_mcu.bd]
}

# rv32_ram reads the image with $readmemh (synthesis and simulation)
set_property CONFIG.INIT_FILE $mem_file [get_bd_cells ram_0]
save_bd_design
puts "INFO: program RAM initialised from $bin_file ([llength $words] words)"
