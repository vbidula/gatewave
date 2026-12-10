create_clock -name clk -period 22.144 [get_ports i_clk]

set_input_delay -clock clk 0 [get_ports -filter {DIRECTION == IN && NAME != i_clk}]
set_output_delay -clock clk 0 [get_ports -filter {DIRECTION == OUT}]

set_property HD.CLK_SRC BUFGCTRL_X0Y0 [get_ports i_clk]