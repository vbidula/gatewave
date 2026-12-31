#!/usr/bin/env -S vivado -mode batch -source

set root [file normalize [file dirname [info script]]/..]
set out $root/build
set proj $out/gatewave/gatewave
set bitdir $root/fw
file mkdir $bitdir

proc run_and_check {run} {
    wait_on_run $run
    if {[get_property PROGRESS [get_runs $run]] ne "100%"} {
        error "$run failed: [get_property STATUS [get_runs $run]]"
    }
}

open_project $proj.xpr

reset_run synth_1
launch_runs synth_1 -jobs 8
run_and_check synth_1

open_run synth_1
report_utilization -file $out/synth_util.rpt
report_timing_summary -file $out/synth_timing.rpt
close_design

launch_runs impl_1 -to_step write_bitstream -jobs 8
run_and_check impl_1

open_run impl_1
report_clocks -file $out/clocks.rpt
report_utilization -file $out/util.rpt
report_timing_summary -file $out/timing.rpt
report_io -file $out/io.rpt
puts "WNS: [get_property STATS.WNS [get_runs impl_1]]  \
    WHS: [get_property STATS.WHS [get_runs impl_1]]"

file copy -force $proj.runs/impl_1/design_1_wrapper.bit $bitdir/gatewave.bit
file copy -force $proj.gen/sources_1/bd/design_1/hw_handoff/design_1.hwh $bitdir/gatewave.hwh
