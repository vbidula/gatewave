import logging
import random

import cocotb
import numpy as np
from cocotb.triggers import ClockCycles, FallingEdge, ReadOnly, RisingEdge

from .tb_utils import generic, reset, start_clock, vhdl_constant

log = logging.getLogger(f"cocotb.{__name__}")


async def check_derived_clk(dut, clk, io_period_ratio: int, check_periods: int = 4):
    npoints = io_period_ratio * check_periods
    clock_record = np.empty(npoints, dtype=np.bool)
    for i in range(npoints):
        await RisingEdge(dut.i_clk)
        await ReadOnly()
        clock_record[i] = clk.value
    # where clk changed
    edges = np.flatnonzero(np.diff(clock_record))
    # n samples between changes
    half_periods = np.diff(edges)
    assert len(edges) >= 2 * check_periods - 1, (
        f"{clk._name}: {len(edges)} edges in {npoints} clocks, "
        f"expected at least {2 * check_periods - 1}"
    )
    assert np.all(half_periods == io_period_ratio // 2), (
        f"{clk._name}: half periods {np.unique(half_periods).tolist()} clocks, "
        f"expected {io_period_ratio // 2}"
    )


async def check_data_on_bclk_fall(dut, npoints: int):
    # codec samples on bclk rising, so lrclk and sdata may only change on its fall
    record = np.empty((npoints, 3), dtype=np.bool)
    for i in range(npoints):
        await RisingEdge(dut.i_clk)
        await ReadOnly()
        record[i] = dut.o_bclk.value, dut.o_lrclk.value, dut.o_sdata.value
    bclk, lrclk, sdata = record.T
    bclk_fell = bclk[:-1] & ~bclk[1:]
    for name, sig in (("o_lrclk", lrclk), ("o_sdata", sdata)):
        changed = np.diff(sig)
        bad = np.flatnonzero(changed & ~bclk_fell)
        assert changed.any(), f"{name}: never changed in {npoints} clocks"
        assert not bad.size, (
            f"{name}: changed without o_bclk falling at clocks {bad[:5].tolist()}"
        )


async def check_sample_req(dut, clks_per_sample: int, nframes: int = 4):
    # o_sample_req: 1 clk wide, once per frame, at a fixed offset to the frame start
    npoints = clks_per_sample * nframes
    record = np.empty((npoints, 2), dtype=np.bool)
    for i in range(npoints):
        await RisingEdge(dut.i_clk)
        await ReadOnly()
        record[i] = dut.o_sample_req.value, dut.o_lrclk.value
    req, lrclk = record.T
    rises = np.flatnonzero(~req[:-1] & req[1:]) + 1
    lrclk_falls = np.flatnonzero(lrclk[:-1] & ~lrclk[1:]) + 1

    assert rises.size >= nframes - 1, (
        f"o_sample_req: {rises.size} pulses in {nframes} frames"
    )
    wide = np.flatnonzero(req[:-1] & req[1:])
    assert not wide.size, f"o_sample_req: high longer than 1 clk at {wide[:5].tolist()}"
    assert np.all(np.diff(rises) == clks_per_sample), (
        f"o_sample_req: periods {np.unique(np.diff(rises)).tolist()} clocks, "
        f"expected {clks_per_sample}"
    )
    # req is registered from the load count, lrclk from the counter after it wraps,
    # so lrclk falls (frame start) 1 clk after req rises
    for rise in rises:
        nxt = lrclk_falls[lrclk_falls >= rise]
        if nxt.size:
            assert nxt[0] - rise == 1, (
                f"o_lrclk fell {nxt[0] - rise} clocks after o_sample_req, expected 1"
            )


async def req_driver(
    dut,
    datal: np.ndarray,
    datar: np.ndarray,
    req_offset: int,
):
    # answers every o_sample_req with one i_valid beat, sampled req_offset edges later,
    # the way the core upstream (wave_gen, mixer) will
    for left, right in zip(datal, datar):
        while True:
            await RisingEdge(dut.i_clk)
            await ReadOnly()
            if dut.o_sample_req.value == 1:
                break
        if req_offset > 1:
            await ClockCycles(dut.i_clk, req_offset - 1)
        await FallingEdge(dut.i_clk)
        dut.i_valid.value = 1
        dut.i_ldata.value = int(left)
        dut.i_rdata.value = int(right)
        await FallingEdge(dut.i_clk)
        dut.i_valid.value = 0
        dut.i_ldata.value = 0
        dut.i_rdata.value = 0


async def driver(
    dut,
    datal: np.ndarray,
    datar: np.ndarray,
    clks_per_sample: int,
    i_valid_offset: int = 0,
):
    npoints = datal.size

    for i in range(npoints * clks_per_sample):
        await FallingEdge(dut.i_clk)
        if i % clks_per_sample == i_valid_offset:
            dut.i_valid.value = 1
            dut.i_ldata.value = int(datal[i // clks_per_sample])
            dut.i_rdata.value = int(datar[i // clks_per_sample])
        else:
            dut.i_valid.value = 0
            dut.i_ldata.value = 0
            dut.i_rdata.value = 0


async def receiver(
    dut,
    npoints: int,
):
    DATA_WIDTH = generic("DATA_WIDTH")
    SLOT_WIDTH = generic("SLOT_WIDTH")
    DATA_SHIFT = SLOT_WIDTH - DATA_WIDTH - 1

    datal_out = []
    datar_out = []
    odata = 0
    lrclk_last = dut.o_lrclk.value
    lrclk_changed = False

    while len(datar_out) < npoints:
        await RisingEdge(dut.o_bclk)
        await ReadOnly()
        if lrclk_changed:
            assert not odata & ((1 << DATA_SHIFT) - 1), "Truncating non zero pad bits"
            odata >>= DATA_SHIFT

            if odata >> (DATA_WIDTH - 1):
                odata -= 1 << DATA_WIDTH
            if dut.o_lrclk.value == 1:
                datal_out.append(odata)
            else:
                datar_out.append(odata)
            odata = 0
            lrclk_changed = 0

        if dut.o_lrclk.value != lrclk_last:
            lrclk_last = dut.o_lrclk.value
            lrclk_changed = True
        else:
            odata = (odata << 1) | int(dut.o_sdata.value)
    return datal_out, datar_out


@cocotb.test()
async def i2s_master_tb(dut):
    DATA_WIDTH = generic("DATA_WIDTH")
    CLK_FREQ_HZ = vhdl_constant("CLK_FREQ_HZ")
    SMPL_FREQ_HZ = vhdl_constant("SMPL_FREQ_HZ")
    CLKS_PER_SAMPLE = CLK_FREQ_HZ // SMPL_FREQ_HZ

    MCLK_RATIO = generic("MCLK_RATIO")
    SLOT_WIDTH = generic("SLOT_WIDTH")
    CLKS_PER_BIT = CLKS_PER_SAMPLE // (2 * SLOT_WIDTH)
    CLKS_PER_MCLK = CLKS_PER_SAMPLE // MCLK_RATIO

    NPOINTS = 100
    max_ampl = 2 ** (DATA_WIDTH - 1) - 1
    rng = np.random.default_rng(random.getrandbits(32))
    datar = np.concatenate(
        [
            rng.integers(-max_ampl - 1, max_ampl, NPOINTS - 5, endpoint=True),
            [0, 1, -1, max_ampl, -max_ampl - 1],
        ]
    )
    rng.shuffle(datar)
    datal = np.roll(datar, 3)

    start_clock(dut)
    dut.i_valid.value = 0
    dut.i_ldata.value = 0
    dut.i_rdata.value = 0
    await reset(dut, cycles=2)
    assert dut.o_sdata.value == 0, "rst did not reset output o_sdata"

    cocotb.start_soon(check_derived_clk(dut, dut.o_bclk, CLKS_PER_BIT))
    cocotb.start_soon(check_derived_clk(dut, dut.o_mclk, CLKS_PER_MCLK))
    cocotb.start_soon(check_derived_clk(dut, dut.o_lrclk, CLKS_PER_SAMPLE))
    cocotb.start_soon(check_data_on_bclk_fall(dut, 4 * CLKS_PER_SAMPLE))
    cocotb.start_soon(check_sample_req(dut, CLKS_PER_SAMPLE))

    cocotb.start_soon(
        driver(
            # If sample is loaded in the last two i_clk cloks of the o_bclk
            # it misses the current frame and gets out on the next
            dut,
            datal,
            datar,
            CLKS_PER_SAMPLE,
            random.randint(0, CLKS_PER_SAMPLE - 3),
        )
    )
    datal_out, datar_out = await receiver(dut, NPOINTS + 1)

    log.info("Dumping data file")
    np.savez("results", datal_out=datal_out, datar_out=datar_out)

    np.testing.assert_equal(
        datal_out[1:],
        datal,
        "left channel of output data does not match the input",
    )
    np.testing.assert_equal(
        datar_out[1:],
        datar,
        "right channel of output data does not match the input",
    )


@cocotb.test()
async def i2s_master_sample_req_tb(dut):
    DATA_WIDTH = generic("DATA_WIDTH")
    CLKS_PER_SAMPLE = vhdl_constant("CLK_FREQ_HZ") // vhdl_constant("SMPL_FREQ_HZ")
    # mirrors WAVE_GEN_LATENCY in synth_pkg (vhdl_constant only parses literals)
    WAVE_GEN_LATENCY = (
        vhdl_constant("PHASE_ACC_LATENCY") + vhdl_constant("SIN_LATENCY") + 1
    )
    # latest answer that still makes the next load (i_valid on the edge before it)
    MAX_REQ_OFFSET = CLKS_PER_SAMPLE - 1

    NPOINTS = 20
    max_ampl = 2 ** (DATA_WIDTH - 1) - 1
    rng = np.random.default_rng(random.getrandbits(32))

    start_clock(dut)
    dut.i_valid.value = 0
    dut.i_ldata.value = 0
    dut.i_rdata.value = 0

    for req_offset in (1, WAVE_GEN_LATENCY, CLKS_PER_SAMPLE // 2, MAX_REQ_OFFSET):
        datal = rng.integers(-max_ampl - 1, max_ampl, NPOINTS, endpoint=True)
        datar = rng.integers(-max_ampl - 1, max_ampl, NPOINTS, endpoint=True)

        await reset(dut, cycles=2)
        drv = cocotb.start_soon(req_driver(dut, datal, datar, req_offset))
        # frame 0 sends the reset words, frame 1 the empty load at the first request,
        # then sample k (answer to request k) goes out in frame k + 2
        datal_out, datar_out = await receiver(dut, NPOINTS + 2)
        await drv

        log.info(f"req_offset {req_offset}: {NPOINTS} samples received")
        np.testing.assert_equal(
            datal_out[2:],
            datal,
            f"req_offset {req_offset}: left channel does not match the input",
        )
        np.testing.assert_equal(
            datar_out[2:],
            datar,
            f"req_offset {req_offset}: right channel does not match the input",
        )
