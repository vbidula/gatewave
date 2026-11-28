import logging

import cocotb
import numpy as np
from cocotb.triggers import RisingEdge

from .tb_utils import generic, reset, start_clock

log = logging.getLogger(f"cocotb.{__name__}")


@cocotb.test()
async def square_tb(dut):
    PHASE_ACC_WIDTH = generic("PHASE_ACC_WIDTH")
    DATA_WIDTH = generic("DATA_WIDTH")

    start_clock(dut)

    await reset(dut)

    assert dut.o_data.value == 0, "rst did not reset output data"

    npoints = 2**PHASE_ACC_WIDTH
    data_out = np.empty(npoints, dtype=np.int32)  # because data is 14 bit signed
    phase_in = np.arange(npoints, dtype=np.int32)

    dut.i_phase.value = int(phase_in[0])
    dut.i_sample_tick.value = 1

    for i in range(npoints):
        await RisingEdge(dut.i_clk)
        data_out[i] = dut.o_data.value.to_signed()
        if i + 1 < npoints:
            dut.i_phase.value = int(phase_in[i + 1])

    log.info("Dumping data file")
    np.savez("results", phase=phase_in, data_out=data_out)

    max_ampl = 2 ** (DATA_WIDTH - 1) - 1
    square_ideal = max_ampl * np.where(
        (np.arange(npoints) >> (PHASE_ACC_WIDTH - 1)) & 1 == 1, -1, 1
    )

    np.testing.assert_equal(
        data_out[1:], square_ideal[:-1], "Produced square wave did not match the model"
    )

    # Band-limited oscillators may be needed in the future when aliasing becomes a problem.
    # In that case FFT will be needed to estimate energy in out of band frequencies
