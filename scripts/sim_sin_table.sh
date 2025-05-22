ghdl -i --std=08 --workdir=build/ src/wavetables/sin_table.vhd tb/wavetables/sin_table_tb.vhd

ghdl -m --std=08 --workdir=build/ sin_table_tb
ghdl -e --std=08 --workdir=build/ sin_table_tb
ghdl -r --std=08 --workdir=build/ sin_table_tb --vcd=sim/wavetables/sin_table.vcd

if [ -f sim/wavetables/sin_table.gtkw ]; then
  gtkwave sim/wavetables/sin_table.gtkw
else
  gtkwave sim/wavetables/sin_table.vcd -a sim/wavetables/sin_table.gtkw -saveonexit
fi