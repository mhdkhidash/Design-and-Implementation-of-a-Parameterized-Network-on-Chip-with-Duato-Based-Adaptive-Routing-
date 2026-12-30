# Run in a fresh Vivado process. Keep a distinct directory for every build.
set root [file dirname [file normalize [info script]]]
cd $root
set out [file join $root build_[clock seconds]]
file mkdir $out
puts "Results: $out"
set fp [open rtl_only.f r]
foreach src [split [read $fp] "\n"] {
    if {[string trim $src] ne ""} { read_verilog -sv [string trim $src] }
}
close $fp
read_verilog -sv {demo.sv fpga/zed_noc.sv}
read_xdc fpga/zedboard.xdc
synth_design -top zed_noc -part xc7z020clg484-1 -verilog_define ZEDBOARD=1
report_utilization -file $out/synthesis.rpt
report_clocks -file $out/clocks.rpt
set found50 0
foreach clk [get_clocks] {
    if {abs([get_property PERIOD $clk]-20.0)<0.001} { set found50 1 }
}
if {!$found50} { error "Missing 50 MHz generated clock. Inspect clocks.rpt" }
opt_design
place_design
phys_opt_design
route_design
write_checkpoint $out/routed.dcp
report_route_status -file $out/route.rpt
report_utilization -file $out/utilization.rpt
report_utilization -hierarchical -file $out/hierarchy.rpt
report_timing_summary -report_unconstrained -file $out/timing.rpt
check_timing -verbose -file $out/check_timing.rpt
report_drc -file $out/drc.rpt
report_methodology -file $out/methodology.rpt
report_power -file $out/power_estimate.rpt
set fd [open $out/slacks.txt w]
set failed 0
foreach {delay metric} {max WNS min WHS} {
    set path [get_timing_paths -delay_type $delay -max_paths 1]
    if {![llength $path]} { close $fd; error "No timing data for $metric" }
    set slack [get_property SLACK $path]
    puts $fd "$metric = $slack ns"
    if {![string is double -strict $slack] || $slack < 0} { set failed 1 }
}
close $fd
if {$failed} {error "Timing failed. Review $out/timing.rpt"}
# Vivado's bitstream DRC is left enabled. No rule severity overrides.
write_bitstream $out/zed_noc.bit
puts "Review reports in $out before programming the ZedBoard."
