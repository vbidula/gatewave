set root [file normalize [file dirname [info script]]/..]
set outdir $root/build/vivado
set partname xc7z020clg400-1

read_vhdl -vhdl2008 [glob $root/src/*.vhd $root/src/waveshapes/*.vhd]
read_xdc $root/syn/wave_gen_ooc.xdc

file mkdir $outdir

synth_design -top wave_gen -part $partname -mode out_of_context

write_checkpoint -force $outdir/post_synth.dcp
report_utilization
opt_design
report_utilization -file $outdir/util.rpt
report_utilization -hierarchical -file $outdir/util_hier.rpt
report_timing_summary -file $outdir/timing.rpt
report_timing -max_paths 10 -sort_by group -file $outdir/timing_worst.rpt
report_methodology -file $outdir/method.rpt