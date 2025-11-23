import cocotb
from cocotb.triggers import Timer, RisingEdge
import numpy as np
import os
import logging

async def clock_gen(clk):
    while True:
        clk.value = 1
        await Timer(5, unit="ns")
        clk.value = 0
        await Timer(5, unit="ns")

async def phase_acc_gen(clk):
    while True:
        await RisingEdge(dut.i_clk)

        clk.value = 1
        await Timer(5, unit="ns")
        clk.value = 0
        await Timer(5, unit="ns")

@cocotb.test()
async def sin_table_tb(dut):
    logger = logging.getLogger("sin_table")
    cocotb.start_soon(clock_gen(dut.i_clk))
    
    dut.i_phase.value = 0
    dut.i_rst.value = 1
    await Timer(20, unit="ns")
    dut.i_rst.value = 0

    PHASE_ACC_WIDTH = int(os.getenv("DUT_PHASE_ACC_WIDTH", len(dut.i_phase)))
    DATA_WIDTH = int(os.getenv("DUT_DATA_WIDTH", len(dut.o_data)))
    LUT_INDEX_WIDTH = int(os.getenv("DUT_LUT_INDEX_WIDTH"))

    frac_width = PHASE_ACC_WIDTH - LUT_INDEX_WIDTH
    phase_step = 1<<(frac_width-1)

    dut.i_phase.value = 0

    dut._log.warning(f"Calculated phase_step {phase_step}")
    npoints = (1 << LUT_INDEX_WIDTH) * 4
    data_out = np.empty(npoints, dtype=np.int16) # because data is 14 bit signed
    phase_in = np.empty(npoints, dtype=np.int32)

    # Initial phase, should be 0
    phase_in[0] = dut.i_phase.value.to_unsigned()

    # +1 because of pipelining
    for i in range(npoints):
        await RisingEdge(dut.i_clk)

        if dut.debug_interp_overflow == 1:
            raise RuntimeError("Overflow during sine wave interpolation.")

        dut.i_phase.value = (dut.i_phase.value.to_unsigned() + phase_step) % 2**PHASE_ACC_WIDTH
        if i < phase_in.size - 1:
            phase_in[i+1] = dut.i_phase.value.to_unsigned()
        data_out[i] = dut.o_data.value.to_signed()

        real_phase = 2 * np.pi * phase_in[i] / 2 ** PHASE_ACC_WIDTH
        data_target = int(np.round(np.sin(real_phase) * (2 ** (DATA_WIDTH - 1) - 1)))
        # TODO: find out if this is true for any config. Currently tested only for defaults
        if np.abs(data_out[i]-data_target) > 1:
            raise RuntimeError("The discrepancy between target and calculated amplitude is too big. " +
            f"Got {data_out[i]} at phase {phase_in[i]},\n expected {data_target}")

    dut._log.info("sin_table_tb finished simulation")
    dut._log.info("Dumping data file")
    np.save(f"sine_interp_{frac_width}", data_out)

