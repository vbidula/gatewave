set_property -dict {PACKAGE_PIN U5 IOSTANDARD LVCMOS33} [get_ports o_mclk_0]
set_property -dict {PACKAGE_PIN R18 IOSTANDARD LVCMOS33} [get_ports o_bclk_0]
set_property -dict {PACKAGE_PIN T17 IOSTANDARD LVCMOS33} [get_ports o_lrclk_0]
set_property -dict {PACKAGE_PIN G18 IOSTANDARD LVCMOS33} [get_ports o_sdata_0]
set_property -dict {PACKAGE_PIN M17 IOSTANDARD LVCMOS33} [get_ports {o_codec_addr_0[0]}]
set_property -dict {PACKAGE_PIN M18 IOSTANDARD LVCMOS33} [get_ports {o_codec_addr_0[1]}]
set_property -dict {PACKAGE_PIN R14 IOSTANDARD LVCMOS33} [get_ports {o_led_0[0]}]
set_property -dict {PACKAGE_PIN P14 IOSTANDARD LVCMOS33} [get_ports {o_led_0[1]}]

set_property -dict {PACKAGE_PIN U9 IOSTANDARD LVCMOS33 PULLUP true} [get_ports IIC_1_0_scl_io]
set_property -dict {PACKAGE_PIN T9 IOSTANDARD LVCMOS33 PULLUP true} [get_ports IIC_1_0_sda_io]

set_false_path -to [get_pins -hier -filter {NAME =~ */u_rst_sync/sync_reg_reg[*]/PRE}]

set_false_path -to [get_ports {o_mclk_0 o_bclk_0 o_lrclk_0 o_sdata_0 o_codec_addr_0[*] o_led_0[*]}]
set_property IOB TRUE [get_ports {o_mclk_0 o_bclk_0 o_lrclk_0 o_sdata_0}]
