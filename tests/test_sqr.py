import logging

import cocotb
import numpy as np

from .tb_utils import generic, reset, start_clock, swipe_phase, vhdl_constant

log = logging.getLogger(f"cocotb.{__name__}")


@cocotb.test()
async def sqr_tb(dut):
    PHASE_ACC_WIDTH = generic("PHASE_ACC_WIDTH")
    DATA_WIDTH = generic("DATA_WIDTH")
    LATENCY = vhdl_constant("SQR_LATENCY")

    start_clock(dut)

    await reset(dut)

    assert dut.o_data.value.to_signed() == 0, "rst did not reset output data"

    npoints = 2**PHASE_ACC_WIDTH
    phase_in, data_out = await swipe_phase(dut, npoints, LATENCY)

    max_ampl = 2 ** (DATA_WIDTH - 1) - 1
    sqr = max_ampl * np.where(
        (np.arange(npoints) >> (PHASE_ACC_WIDTH - 1)) & 1 == 1, -1, 1
    )

    log.info("Dumping data file")
    np.savez("results", phase=phase_in, data_out=data_out, model=sqr)

    np.testing.assert_equal(
        data_out, sqr, "Produced square wave did not match the model"
    )

    # Band-limited oscillators may be needed in the future when aliasing becomes a problem.
    # In that case FFT will be needed to estimate energy in out of band frequencies
