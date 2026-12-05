import logging

import cocotb
import numpy as np

from .tb_utils import generic, reset, start_clock, swipe_phase, vhdl_constant

log = logging.getLogger(f"cocotb.{__name__}")


@cocotb.test()
async def saw_tb(dut):
    PHASE_ACC_WIDTH = generic("PHASE_ACC_WIDTH")
    DATA_WIDTH = generic("DATA_WIDTH")
    LATENCY = vhdl_constant("SAW_LATENCY")

    start_clock(dut)

    await reset(dut)

    assert dut.o_data.value.to_signed() == 0, "rst did not reset output data"

    npoints = 2**PHASE_ACC_WIDTH
    phase_in, data_out = await swipe_phase(dut, npoints, LATENCY)

    ramp = phase_in >> (PHASE_ACC_WIDTH - DATA_WIDTH)
    msbid = 1 << DATA_WIDTH - 1
    ramp = np.where(ramp & msbid, ramp - (1 << DATA_WIDTH), ramp).astype(np.int32)

    log.info("Dumping data file")
    np.savez("results", phase=phase_in, data_out=data_out, model=ramp)

    np.testing.assert_equal(
        data_out, ramp, "Simulated sawtooth output does not match the model."
    )
