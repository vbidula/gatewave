import cocotb
from cocotb.triggers import Timer, RisingEdge
import numpy as np
import os


async def clock_gen(clk):
    while True:
        clk.value = 1
        await Timer(5, unit="ns")
        clk.value = 0
        await Timer(5, unit="ns")

@cocotb.test()
async def phase_acc_tb(dut):
    cocotb.start_soon(clock_gen(dut.i_clk))
    
    dut.i_rst.value = 1
    await Timer(20, unit="ns")
    dut.i_rst.value = 0

    freq_width = int(os.getenv("FREQ_WIDTH", len(dut.i_freq)))
    base_step_width = int(os.getenv("BASE_STEP_WIDTH"))
    phase_acc_width = int(os.getenv("PHASE_ACC_WIDTH"), len(dut.o_phase_acc))
    clk_freq_mhz = int(os.getenv("CLK_FREQ_MHZ"))

    # i_freq is 25 bit wide, last 11 bits are fractional
    dut._log.info(f"Setting input frequency to 0Hz")
    dut.i_freq.value = 0

    nsteps = 40
    phase_out = np.empty(nsteps, dtype=np.int32)

    # +1 because of pipelining
    for i in range(nsteps + 1):
        await RisingEdge(dut.i_clk)
        if i >= 1:
            phase_out[i-1] = dut.o_phase_acc.value.integer
        if i == nsteps // 4:
            dut._log.info(f"Setting input frequency to A5=880Hz")
            dut.i_freq.value = 400 << 11
        if i == nsteps // 2:
            dut._log.info(f"Setting input frequency to A4=440Hz")
            dut.i_freq.value = 880 << 11
        if i == nsteps // 4 * 3:
            dut._log.info(f"Setting input frequency to A4=0Hz")
            dut.i_freq.value = 0

    #TODO: create a python model and add comparions to the test.

    dut._log.info("phase_acc_tb finished simulation")
    dut._log.info("Dumping data file")
    np.save(f"phase_acc", phase_out)