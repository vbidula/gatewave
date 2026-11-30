import logging

import cocotb
import numpy as np
from cocotb.triggers import FallingEdge, ReadOnly, RisingEdge

from .tb_utils import generic, reset, start_clock

log = logging.getLogger(f"cocotb.{__name__}")


@cocotb.test()
async def saw_tb(dut):
    PHASE_ACC_WIDTH = generic("PHASE_ACC_WIDTH")
    DATA_WIDTH = generic("DATA_WIDTH")

    start_clock(dut)

    await reset(dut)

    assert dut.o_data.value == 0, "rst did not reset output data"

    npoints = 2**PHASE_ACC_WIDTH
    data_out = np.empty(npoints, dtype=np.int32)  # because data is 14 bit signed
    phase_in = np.arange(npoints, dtype=np.int32)

    dut.i_sample_tick.value = 1

    for i in range(npoints):
        await FallingEdge(dut.i_clk)
        dut.i_phase.value = int(phase_in[i])
        await RisingEdge(dut.i_clk)
        await ReadOnly()
        data_out[i] = dut.o_data.value.to_signed()

    log.info("Dumping data file")
    np.savez("results", phase=phase_in, data_out=data_out)

    ramp = phase_in >> (PHASE_ACC_WIDTH - DATA_WIDTH)
    msbid = 1 << DATA_WIDTH - 1
    ramp = np.where(ramp & msbid, ramp - (1 << DATA_WIDTH), ramp).astype(np.int32)

    np.testing.assert_equal(
        data_out, ramp, "Simulated sawtooth output does not match the model."
    )
