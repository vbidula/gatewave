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

    phase_width = int(dut._id("PHASE_WIDTH", extended=False))
    data_width = int(dut._id("DATA_WIDTH", extended=False))

    # dut.i_phase.value = 0

    for phase in np.arange(2 * 2 ** phase_width):
        await RisingEdge(dut.i_clk)
        dut.i_phase.value = int(phase % 2 ** phase_width)

    dut._log.info("sin_table_tb finished simulation")
    # assert dut.o_data.value[0] == 0, "my_signal_2[0] is not 0!"