# Synthesis + implementation + bitstream for riscv_mcu.
#
#   vivado -mode batch -source riscvDesign/scripts/build_bitstream.tcl
#
# Output: riscvDesign/build/riscv_mcu.bit (+ .ltx probes file for the JTAG-AXI)

set script_dir [file dirname [file normalize [info script]]]
set top_dir    [file normalize [file join $script_dir ..]]
set out_dir    [file join $top_dir build]
set jobs       4

if {[current_project -quiet] eq ""} {
    open_project [file join $out_dir riscv_mcu riscv_mcu.xpr]
}

reset_run synth_1
launch_runs impl_1 -to_step write_bitstream -jobs $jobs
wait_on_run impl_1

if {[get_property PROGRESS [get_runs impl_1]] ne "100%"} {
    error "implementation failed, see [get_property DIRECTORY [get_runs impl_1]]"
}

open_run impl_1
set wns [get_property SLACK [get_timing_paths -max_paths 1 -nworst 1 -setup]]
report_utilization -file [file join $out_dir utilization.rpt]
report_timing_summary -file [file join $out_dir timing.rpt]

set run_dir [get_property DIRECTORY [get_runs impl_1]]
file copy -force [file join $run_dir riscv_mcu_wrapper.bit] [file join $out_dir riscv_mcu.bit]
foreach ltx [glob -nocomplain [file join $run_dir *.ltx]] {
    file copy -force $ltx [file join $out_dir riscv_mcu.ltx]
}
puts "INFO: bitstream: [file join $out_dir riscv_mcu.bit]  (setup WNS = $wns ns)"
if {$wns < 0} { puts "CRITICAL WARNING: timing not met" }
