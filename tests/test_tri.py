import logging

import cocotb
import numpy as np

from .tb_utils import generic, reset, start_clock, swipe_phase, vhdl_constant

log = logging.getLogger(f"cocotb.{__name__}")


@cocotb.test()
async def tri_tb(dut):
    PHASE_ACC_WIDTH = generic("PHASE_ACC_WIDTH")
    DATA_WIDTH = generic("DATA_WIDTH")
    LATENCY = vhdl_constant("TRI_LATENCY")

    start_clock(dut)

    await reset(dut)

    assert dut.o_data.value.to_signed() == 0, "rst did not reset output data"

    npoints = 2**PHASE_ACC_WIDTH
    phase_in, data_out = await swipe_phase(dut, npoints, LATENCY)

    msbid = 1 << DATA_WIDTH
    # shift by 1/4 cycle so it starts at 0; keep phase at bitwidth DATA_WIDTH + 1
    sp = ((phase_in >> (PHASE_ACC_WIDTH - DATA_WIDTH - 1)) + (1 << DATA_WIDTH - 1)) & (
        (1 << DATA_WIDTH + 1) - 1
    )
    tri = (np.where(sp & msbid, ~sp, sp) & (msbid - 1)) - msbid // 2

    log.info("Dumping data file")
    np.savez("results", phase=phase_in, data_out=data_out, model=tri)
    np.testing.assert_equal(
        data_out, tri, "Simulated triangle output does not match the model."
    )
