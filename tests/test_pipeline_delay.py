import logging
import random

import cocotb
import numpy as np
from cocotb.triggers import FallingEdge, ReadOnly

from .tb_utils import (
    generic,
    reset,
    start_clock,
)

log = logging.getLogger(f"cocotb.{__name__}")


async def check_stream(dut, data_width, delay_clk):
    rng = np.random.default_rng(random.getrandbits(32))
    MAX_DATA = (1 << data_width) - 1
    NPOINTS = 1000

    i_data = rng.uniform(0, MAX_DATA + 1, NPOINTS).astype(np.int64)
    i_valid = rng.uniform(0, 2, NPOINTS).astype(np.bool)
    o_data = np.empty_like(i_data)
    o_valid = np.empty_like(i_valid)

    for i in range(NPOINTS + delay_clk):
        await FallingEdge(dut.i_clk)
        if i < NPOINTS:
            dut.i_valid.value = int(i_valid[i])
            dut.i_data.value = int(i_data[i])
        else:
            dut.i_valid.value = 0  # flush the pipeline
        await ReadOnly()
        if i >= delay_clk:
            o_data[i - delay_clk] = dut.o_data.value.to_unsigned()
            o_valid[i - delay_clk] = dut.o_valid.value

    np.testing.assert_equal(
        o_data, i_data, "Delayed output data does not match the input data"
    )
    np.testing.assert_equal(
        o_valid, i_valid, "Delayed output valid does not match the input valid"
    )


async def check_reset_flush(dut, data_width: int, delay_clk: int) -> None:
    if delay_clk == 0:
        return

    for _ in range(delay_clk):
        await FallingEdge(dut.i_clk)
        dut.i_valid.value = 1
        dut.i_data.value = random.getrandbits(data_width)

    # The next rising edge is the reset edge
    await FallingEdge(dut.i_clk)
    dut.i_rst.value = 1
    await ReadOnly()
    assert dut.o_valid.value == 1, "line not full before reset, check proves nothing"

    first = random.getrandbits(data_width)
    for i in range(delay_clk + 1):
        await FallingEdge(dut.i_clk)
        if i == 0:
            dut.i_rst.value = 0
            dut.i_data.value = first  # first sample after reset
        else:
            dut.i_data.value = random.getrandbits(data_width)
        await ReadOnly()
        if i < delay_clk:
            assert dut.o_valid.value == 0, f"pre-reset sample leaked out {i} clocks after reset"
        else:
            assert dut.o_valid.value == 1, "first post-reset sample did not arrive"
            assert dut.o_data.value.to_unsigned() == first, "first post-reset sample has wrong data"

@cocotb.test()
async def pipeline_delay_tb(dut):
    
    DATA_WIDTH = generic("DATA_WIDTH")
    DELAY_CLK = generic("DELAY_CLK")
    start_clock(dut)

    if DELAY_CLK > 0:
        await reset(dut)
        await ReadOnly()

        assert dut.o_valid.value == 0, "rst did not reset output valid"

    
    await check_stream(dut, DATA_WIDTH, DELAY_CLK)
    await check_reset_flush(dut, DATA_WIDTH, DELAY_CLK)
    
