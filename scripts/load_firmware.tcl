# Load a firmware image into the PicoRV32 program RAM over JTAG and start it.
#
#   vivado -mode batch -source riscvDesign/scripts/load_firmware.tcl \
#          -tclargs [firmware.bin] [-program]
#
#   firmware.bin  default: riscvDesign/firmware/build/firmware.bin
#   -program      (re)program the FPGA with riscvDesign/build/riscv_mcu.bit first
#                 (done automatically when the FPGA has no JTAG-AXI core yet)
#
# Sequence: hold CPU in reset (axi_gpio_ctrl) -> write RAM through jtag_axi_0
#           -> read back and compare -> release reset (CPU starts at 0x0).
# Open a serial terminal (115200 8N1) on the Cmod A7 COM port before running.

set script_dir [file dirname [file normalize [info script]]]
set top_dir    [file normalize [file join $script_dir ..]]
set bin_file   [file join $top_dir firmware build firmware.bin]
set bit_file   [file join $top_dir build riscv_mcu.bit]
set ltx_file   [file join $top_dir build riscv_mcu.ltx]
set force_prog 0

foreach a $argv {
    if {$a eq "-program"} { set force_prog 1 } else { set bin_file [file normalize $a] }
}

set RAM_BASE   0x00000000
set RAM_SIZE   0x10000
set CTRL_GPIO  0x40010000
set BURST      64    ;# words per read burst (verify)
set BATCH      128   ;# write transactions per run_hw_axi call

# ---------------------------------------------------------------------------
# Measured on the board (Vivado 2026.1, jtag_axi in AXI4 mode): reads are
# correct, but write data lags the address by one beat (each write stores the
# data of the previous write) and long write bursts lose more beats. So every
# word is written as a single-beat transaction issued twice to the same
# address: the second one lands the right data whether the lag is 0 or 1.
# Everything is read back and verified before the CPU is released.

proc hex8 {v} { format %08X [expr {$v & 0xFFFFFFFF}] }

# words: list of {addr data} pairs
proc axi_write_words {pairs} {
    global hw_axi
    set txns {}
    set k 0
    foreach p $pairs {
        lassign $p addr data
        foreach rep {a b} {
            lappend txns [create_hw_axi_txn -force wr_${k}_$rep $hw_axi -type write \
                              -address [hex8 $addr] -len 1 -data [hex8 $data]]
        }
        incr k
    }
    run_hw_axi -quiet $txns
    delete_hw_axi_txn $txns
}

proc axi_write {addr data} { axi_write_words [list [list $addr $data]] }

# Returns n words starting at addr (DATA string: last beat first, 8 hex digits each)
proc axi_read {addr n} {
    global hw_axi
    set t [create_hw_axi_txn -force rd_txn $hw_axi -type read -address [hex8 $addr] -len $n]
    run_hw_axi -quiet $t
    set s [string map {_ "" " " ""} [get_property DATA $t]]
    delete_hw_axi_txn $t
    if {[string length $s] != 8*$n} { error "AXI read at 0x[hex8 $addr]: got '$s'" }
    set words {}
    for {set i [expr {$n - 1}]} {$i >= 0} {incr i -1} {
        lappend words [expr {"0x[string range $s [expr {$i*8}] [expr {$i*8+7}]]"}]
    }
    return $words
}

# ---------------------------------------------------------------------------
if {![file exists $bin_file]} { error "$bin_file not found: build the firmware first" }
set fh [open $bin_file rb]
set raw [read $fh]
close $fh
while {[string length $raw] % 4} { append raw "\x00" }
if {[string length $raw] > $RAM_SIZE} { error "firmware ([string length $raw] bytes) larger than RAM" }
binary scan $raw iu* image
puts "INFO: [llength $image] words from $bin_file"

open_hw_manager
connect_hw_server -allow_non_jtag
open_hw_target
set dev [lindex [get_hw_devices xc7a35t*] 0]
current_hw_device $dev
refresh_hw_device -quiet $dev

if {$force_prog || [llength [get_hw_axis -quiet]] == 0} {
    if {![file exists $bit_file]} { error "$bit_file not found: run build_bitstream.tcl first" }
    puts "INFO: programming FPGA with $bit_file"
    set_property PROGRAM.FILE $bit_file $dev
    if {[file exists $ltx_file]} { set_property PROBES.FILE $ltx_file $dev }
    program_hw_devices $dev
    refresh_hw_device $dev
}
set hw_axi [lindex [get_hw_axis] 0]
reset_hw_axi $hw_axi

# Hold the CPU in reset
axi_write $CTRL_GPIO 1
if {([lindex [axi_read $CTRL_GPIO 1] 0] & 1) != 1} { error "could not hold the CPU in reset (CTRL GPIO)" }

# Write the image
set n [llength $image]
set t0 [clock milliseconds]
for {set i 0} {$i < $n} {incr i $BATCH} {
    set pairs {}
    set j $i
    foreach w [lrange $image $i [expr {$i + $BATCH - 1}]] {
        lappend pairs [list [expr {$RAM_BASE + 4*$j}] $w]
        incr j
    }
    axi_write_words $pairs
}
puts "INFO: written in [expr {([clock milliseconds] - $t0) / 1000.0}] s"

# Verify
set errors 0
for {set i 0} {$i < $n} {incr i $BURST} {
    set chunk [lrange $image $i [expr {$i + $BURST - 1}]]
    set back  [axi_read [expr {$RAM_BASE + 4*$i}] [llength $chunk]]
    set j $i
    foreach exp $chunk got $back {
        if {$exp != $got} {
            if {$errors < 10} { puts "ERROR: address 0x[hex8 [expr {4*$j}]]: wrote 0x[hex8 $exp] read 0x[hex8 $got]" }
            incr errors
        }
        incr j
    }
}
if {$errors} { error "verify failed ($errors words), CPU left in reset" }
puts "INFO: [expr {4*$n}] bytes written and verified"

# Release the CPU: it starts at 0x00000000
axi_write $CTRL_GPIO 0
if {([lindex [axi_read $CTRL_GPIO 1] 0] & 1) != 0} { error "could not release the CPU (CTRL GPIO)" }
puts "INFO: CPU running"

close_hw_target
disconnect_hw_server
