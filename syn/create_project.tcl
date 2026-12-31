#!/usr/bin/env -S vivado -mode batch -source

set root [file normalize [file dirname [info script]]/..]
set partname xc7z020clg400-1
set boardname {tul.com.tw:pynq-z2:part0:1.0}

set store $::env(HOME)/.Xilinx/Vivado/2025.1/xhub/board_store/xilinx_board_store
set_param board.repoPaths [list $store/XilinxBoardStore/Vivado/2025.1/boards/TUL]

create_project gatewave "$root/build/gatewave" -part $partname -force
cd "$root/build/gatewave"
set_property board_part $boardname [current_project]

add_files [glob $root/src/*.vhd $root/src/waveshapes/*.vhd]
set_property file_type {VHDL 2008} [get_files *.vhd]
set_property file_type VHDL [get_files gatewave_top.vhd]
update_compile_order -fileset sources_1

create_bd_design design_1

set ps [create_bd_cell -type ip -vlnv xilinx.com:ip:processing_system7: ps7]
apply_bd_automation -rule xilinx.com:bd_rule:processing_system7 \
    -config {make_external "FIXED_IO, DDR" apply_board_preset "1"} $ps
set_property -dict {
    CONFIG.PCW_FPGA0_PERIPHERAL_FREQMHZ 100
    CONFIG.PCW_I2C1_PERIPHERAL_ENABLE 1
    CONFIG.PCW_I2C1_I2C1_IO EMIO
    CONFIG.PCW_USE_M_AXI_GP0 0
} $ps

create_bd_cell -type module -reference gatewave_top gatewave_top_0
connect_bd_net [get_bd_pins ps7/FCLK_CLK0] [get_bd_pins gatewave_top_0/i_clk_100]
connect_bd_net [get_bd_pins ps7/FCLK_RESET0_N] [get_bd_pins gatewave_top_0/i_rst_n]

make_bd_pins_external [get_bd_pins gatewave_top_0/o_*]
make_bd_intf_pins_external [get_bd_intf_pins ps7/IIC_1]

validate_bd_design
save_bd_design
set_property synth_checkpoint_mode None [get_files design_1.bd]

add_files -norecurse [make_wrapper -files [get_files design_1.bd] -top]
set_property top design_1_wrapper [current_fileset]
add_files -fileset constrs_1 $root/syn/gatewave_top.xdc


