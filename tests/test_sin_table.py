import cocotb
from cocotb.triggers import Timer, RisingEdge
import numpy as np


async def clock_gen(clk):
    while True:
        clk.value = 1
        await Timer(5, units="ns")
        clk.value = 0
        await Timer(5, units="ns")

@cocotb.test()
async def sin_table_tb(dut):
    """Try accessing the design."""
    cocotb.start_soon(clock_gen(dut.i_clk))
    
    dut.i_rst.value = 1
    await Timer(40, units="ns")
    dut.i_rst.value = 0

    phase_acc_width = int(dut._id("PHASE_ACC_WIDTH", extended=False))
    lut_index_width = int(dut._id("LUT_INDEX_WIDTH", extended=False))
    frac_width = phase_acc_width - lut_index_width
    data_width = int(dut._id("DATA_WIDTH", extended=False))
    frac_width = phase_acc_width - lut_index_width
    phase_step = 1<<(frac_width-1) if frac_width else 0.5

    dut.i_phase_cnt.value = 0

    dut._log.warning(f"Calculated phase_step {phase_step}")
    npoints = 1 << lut_index_width
    data_out = np.empty(npoints, dtype=np.int16) # because data is 14 bit signed

    # +1 because of pipelining
    for i in range(npoints + 1):
        await RisingEdge(dut.i_clk)
        if phase_step >= 1:
            dut.i_phase_cnt.value = (dut.i_phase_cnt.value.integer + phase_step) % 2**phase_acc_width
        elif phase_step == 0.5:
            dut.i_phase_cnt.value = (dut.i_phase_cnt.value.integer + i % 2) % 2**phase_acc_width
        if i >= 1:
            data_out[i-1] = dut.o_data.value.integer

    dut._log.info("sin_table_tb finished simulation")
    dut._log.info("Dumping data file")
    np.save(f"sine_interp_{frac_width}", data_out)
    # assert 0==1
    # assert dut.o_data.value[0] == 0, "my_signal_2[0] is not 0!"
