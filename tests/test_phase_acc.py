import logging
import random

import cocotb
import numpy as np
from cocotb.triggers import FallingEdge, ReadOnly, RisingEdge

from .tb_utils import generic, reset, start_clock

log = logging.getLogger(f"cocotb.{__name__}")


def regular_schedule(
    npoints: int, increment: int
) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    rst = np.zeros(npoints, dtype=np.int64)
    rst[0] = 1
    tick = np.zeros(npoints, dtype=np.int64)
    tick[2::4] = 1
    inc = np.full(npoints, increment, dtype=np.int64)
    return rst, tick, inc


async def drive(dut, rst: np.ndarray, tick: np.ndarray, inc: np.ndarray) -> np.ndarray:
    phase_out = np.empty(rst.size, dtype=np.int64)

    for i in range(rst.size):
        await FallingEdge(dut.i_clk)
        dut.i_rst.value = int(rst[i])
        dut.i_sample_tick.value = int(tick[i])
        dut.i_inc.value = int(inc[i])
        await RisingEdge(dut.i_clk)
        await ReadOnly()
        phase_out[i] = dut.o_phase_acc.value.to_unsigned()
    return phase_out


def model(
    rst: np.ndarray,
    tick: np.ndarray,
    inc: np.ndarray,
    acc_width: int,
    phase_acc_width: int,
) -> np.ndarray:
    phase_acc = 0
    phase_out = np.empty(rst.size, dtype=np.int64)
    for i in range(rst.size):
        if rst[i] == 1:
            phase_acc = 0
        elif tick[i] == 1:
            phase_acc = (phase_acc + inc[i]) % 2**acc_width
        phase_out[i] = phase_acc >> (acc_width - phase_acc_width)
    return phase_out


@cocotb.test()
async def phase_acc_tb(dut):
    PHASE_ACC_WIDTH = generic("PHASE_ACC_WIDTH")
    ACC_WIDTH = generic("ACC_WIDTH")
    INC = random.getrandbits(ACC_WIDTH)
    NCLOCKS = 400
    np.random.seed(random.getrandbits(32))

    dut.i_inc.value = INC
    dut.i_rst.value = 0
    dut.i_sample_tick.value = 0

    start_clock(dut)

    # ============================================================
    # reset check

    rst, tick, inc = regular_schedule(NCLOCKS, INC)

    await drive(dut, rst, tick, inc)

    assert dut.o_phase_acc.value.to_unsigned() > 0, "Phase did not advance before reset"
    await reset(dut)
    assert dut.o_phase_acc.value.to_unsigned() == 0, "rst=1 did not reset the phase"

    # ============================================================
    # bit exact check

    rst, tick, inc = regular_schedule(NCLOCKS, INC)

    phase_out = await drive(dut, rst, tick, inc)
    phase_ref = model(rst, tick, inc, ACC_WIDTH, PHASE_ACC_WIDTH)

    np.testing.assert_equal(
        phase_out, phase_ref, "Bit exact check failed simulated phase."
    )

    # ============================================================
    # irregular ticks behaviour check

    rst, _, inc = regular_schedule(NCLOCKS, INC)
    tick = np.random.randint(0, 2, NCLOCKS, dtype=np.int64)

    phase_out = await drive(dut, rst, tick, inc)
    phase_ref = model(rst, tick, inc, ACC_WIDTH, PHASE_ACC_WIDTH)

    np.testing.assert_equal(
        phase_out,
        phase_ref,
        "Bit exact check failed simulated phase on irregular tick interval.",
    )

    # ============================================================
    # back-to-back ticks behaviour check

    rst, tick, inc = regular_schedule(NCLOCKS, INC)
    tick.fill(1)

    phase_out = await drive(dut, rst, tick, inc)
    phase_ref = model(rst, tick, inc, ACC_WIDTH, PHASE_ACC_WIDTH)

    np.testing.assert_equal(
        phase_out,
        phase_ref,
        "Bit exact check failed simulated phase on back-to-back ticks behaviour check.",
    )

    # ============================================================
    # largest increment behaviour check

    rst, tick, inc = regular_schedule(NCLOCKS, INC)
    inc[:] = 2**ACC_WIDTH - 1

    phase_out = await drive(dut, rst, tick, inc)
    phase_ref = model(rst, tick, inc, ACC_WIDTH, PHASE_ACC_WIDTH)

    np.testing.assert_equal(
        phase_out,
        phase_ref,
        "Bit exact check failed simulated phase on largest increment behaviour check.",
    )

    # ============================================================
    # phase continuity check
    INC2 = random.getrandbits(ACC_WIDTH)

    rst, tick, inc = regular_schedule(NCLOCKS, INC)
    inc[NCLOCKS // 2 :] = INC2

    phase_out = await drive(dut, rst, tick, inc)
    phase_ref = model(rst, tick, inc, ACC_WIDTH, PHASE_ACC_WIDTH)

    np.testing.assert_equal(
        phase_out,
        phase_ref,
        "Bit exact check failed simulated phase for increment changed mid run",
    )

    # ============================================================
    # reset mid run check
    rst, tick, inc = regular_schedule(NCLOCKS, INC)
    rst[NCLOCKS // 2] = 1

    phase_out = await drive(dut, rst, tick, inc)
    phase_ref = model(rst, tick, inc, ACC_WIDTH, PHASE_ACC_WIDTH)

    np.testing.assert_equal(
        phase_out,
        phase_ref,
        "Bit exact check failed simulated phase for reset applied mid run",
    )

    # ============================================================
    # cents check based on freq to inc formula on the ARM
    FS_HZ = 44100  # sample freq in Hz
    f2inc = lambda f: round(f / FS_HZ * 2**ACC_WIDTH)
    freqs = [27.5, 440.0, 4186.0]

    NCLOCKS = NCLOCKS * 10
    TOLERANCE = 1e-3  # in cents

    for f_target in freqs:
        rst, tick, inc = regular_schedule(NCLOCKS, f2inc(f_target))
        tick.fill(1)

        phase_out = await drive(dut, rst, tick, inc)

        log.info("Dumping data file")
        np.savez(f"results_{f_target:.2f}", phase=phase_out)


        phase = np.unwrap(phase_out[2:], period=2**PHASE_ACC_WIDTH)
        slope = np.polyfit(np.arange(phase.size), phase, 1)[0]
        f_hz = slope / 2**PHASE_ACC_WIDTH * FS_HZ
        err_cent = np.abs(1200 * np.log2(f_hz / f_target))
        log.info(f"Estimated error of {err_cent:.2e} cents at {f_target} Hz")
        assert err_cent < TOLERANCE, (
            f"Measured freq at {f_target} Hz did not meet tolerance of {TOLERANCE} cents"
        )
