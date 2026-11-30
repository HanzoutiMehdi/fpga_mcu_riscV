# Behavioral simulation of the whole MCU running the firmware (xsim).
# Bakes firmware/build/firmware.bin into the RAM first.
#
#   vivado -mode batch -source riscvDesign/scripts/simulate.tcl

set script_dir [file dirname [file normalize [info script]]]
set top_dir    [file normalize [file join $script_dir ..]]

if {[current_project -quiet] eq ""} {
    open_project [file join $top_dir build riscv_mcu riscv_mcu.xpr]
}
set argv {}
source [file join $script_dir bake_firmware.tcl]
generate_target simulation [get_files riscv_mcu.bd]

set tb [file join $top_dir sim tb_riscv_mcu.v]
if {[llength [get_files -quiet -of_objects [get_filesets sim_1] $tb]] == 0} {
    add_files -fileset sim_1 -norecurse $tb
}
set_property top tb_riscv_mcu [get_filesets sim_1]
set_property top_lib xil_defaultlib [get_filesets sim_1]
set_property -name {xsim.simulate.runtime} -value {all} -objects [get_filesets sim_1]
update_compile_order -fileset sim_1

launch_simulation -simset sim_1 -mode behavioral
close_sim
