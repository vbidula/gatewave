ghdl -i --std=08 sin_table.vhd tb_sin_table.vhd
ghdl -m --std=08 tb_sin_table
ghdl -e --std=08 tb_sin_table
ghdl -r --std=08 tb_sin_table --vcd=tb_sin_table.vcd --stop-time=200ns
gtkwave tb_sin_table.config.gtkw