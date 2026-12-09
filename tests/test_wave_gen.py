import logging

import cocotb
import numpy as np
from cocotb.triggers import FallingEdge, ReadOnly

from .tb_utils import generic, reset, start_clock, vhdl_constant

log = logging.getLogger(f"cocotb.{__name__}")


@cocotb.test()
async def wave_gen_tb(dut):
    ACC_WIDTH = generic("ACC_WIDTH")
    PHASE_ACC_WIDTH = generic("PHASE_ACC_WIDTH")
    DATA_WIDTH = generic("DATA_WIDTH")
    SIN_LUT_INDEX_WIDTH = generic("SIN_LUT_INDEX_WIDTH")
    # Mirrors WAVE_GEN_LATENCY in synth_pkg: phase_acc + slowest wave + output mux.
    # vhdl_constant() only reads plain numbers, not expressions.
    LATENCY = (
        vhdl_constant("PHASE_ACC_LATENCY")
        + max(vhdl_constant(f"{w}_LATENCY") for w in ("SIN", "SAW", "TRI", "SQR"))
        + 1
    )

    NPOINTS = 8000
    SEGMENT = 1000  # samples between wave switches
    INC = 2**ACC_WIDTH // 997  # ~997 samples per period, not a power of 2

    # Stimulus: valid every clock, wave select cycles sin -> saw -> tri -> sqr.
    sel = (np.arange(NPOINTS) // SEGMENT) % 4

    # Phase model: phase_acc outputs the accumulator *after* the increment,
    # so sample k carries (k + 1) * INC.
    acc = ((np.arange(NPOINTS, dtype=np.int64) + 1) * INC) % 2**ACC_WIDTH
    phase = acc >> (ACC_WIDTH - PHASE_ACC_WIDTH)

    # Wave models, copied from the per-wave tests.
    max_ampl = 2 ** (DATA_WIDTH - 1) - 1

    saw = phase >> (PHASE_ACC_WIDTH - DATA_WIDTH)
    saw = np.where(saw & (1 << DATA_WIDTH - 1), saw - (1 << DATA_WIDTH), saw)

    msbid = 1 << DATA_WIDTH
    sp = ((phase >> (PHASE_ACC_WIDTH - DATA_WIDTH - 1)) + (1 << DATA_WIDTH - 1)) & (
        (1 << DATA_WIDTH + 1) - 1
    )
    tri = (np.where(sp & msbid, ~sp, sp) & (msbid - 1)) - msbid // 2

    sqr = max_ampl * np.where((phase >> (PHASE_ACC_WIDTH - 1)) & 1, -1, 1)

    start_clock(dut)
    dut.i_valid.value = 0
    dut.i_inc.value = INC
    dut.i_wave_sel.value = 0
    await reset(dut)

    data_out = np.empty(NPOINTS, dtype=np.int64)
    # sin has no bit-exact model. The exact reference is probed from the u_sin instance
    # below (sin itself is verified by test_sin)
    sin_out = []

    for i in range(NPOINTS + LATENCY):
        await FallingEdge(dut.i_clk)
        if i < NPOINTS:
            dut.i_valid.value = 1
            dut.i_wave_sel.value = int(sel[i])
        else:
            dut.i_valid.value = 0
        await ReadOnly()
        if dut.u_sin.o_valid.value == 1:
            sin_out.append(dut.u_sin.o_data.value.to_signed())
        if i < LATENCY:
            assert dut.o_valid.value == 0, (
                f"o_valid high during pipeline fill, step {i}"
            )
        else:
            assert dut.o_valid.value == 1, f"o_valid low for sample {i - LATENCY}"
            data_out[i - LATENCY] = dut.o_data.value.to_signed()

    log.info("Dumping data file")
    np.savez("results", phase=phase, sel=sel, data_out=data_out)

    assert len(sin_out) == NPOINTS, (
        f"u_sin produced {len(sin_out)} samples, expected {NPOINTS}"
    )
    model = np.select(
        [sel == 0, sel == 1, sel == 2, sel == 3], [np.array(sin_out), saw, tri, sqr]
    )
    np.testing.assert_equal(data_out, model, "wave_gen output does not match the model")
