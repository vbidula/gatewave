import logging

import cocotb
import numpy as np
from cocotb.triggers import ClockCycles, RisingEdge
from fpmath import UFixedPoint

from .tb_utils import generic, reset, start_clock

log = logging.getLogger(f"cocotb.{__name__}")


def set_freq(dut, hz: float):
    # i_freq is 25 bit wide, last 11 bits are fractional; bdata is always np.ndarray
    fp = int(UFixedPoint(generic("FREQ_WIDTH"), generic("FREQ_FRAC"), hz).bdata[0])
    if dut.i_freq.value != fp:
        log.debug(f"Setting input freq to {hz} Hz")
        dut.i_freq.value = fp


@cocotb.test()
async def phase_acc_tb(dut):
    start_clock(dut)

    set_freq(dut, 0)
    await reset(dut, cycles=2)
    set_freq(dut, 440)
    await ClockCycles(dut.i_clk, 10)
    assert dut.o_phase_acc.value != 0, "rst=1 did not reset the phase"
    await reset(dut, cycles=2)

    assert dut.o_phase_acc.value == 0, "rst=1 did not reset the phase"

    PHASE_ACC_WIDTH = generic("PHASE_ACC_WIDTH")
    CLK_FREQ_MHZ = generic("CLK_FREQ_MHZ")
    # FREQ_WIDTH = generic("FREQ_WIDTH")
    # BASE_STEP_WIDTH = generic("BASE_STEP_WIDTH")
    # INTERNAL_ACC_EXTRA_WIDTH: int = generic("INTERNAL_ACC_EXTRA_WIDTH")

    nsteps = 2000
    freqs = [27.5, 440.0, 4186.0]

    phase_out = np.empty(nsteps * len(freqs), dtype=np.int32)

    for i in range(nsteps * len(freqs)):
        await RisingEdge(dut.i_clk)
        phase_out[i] = dut.o_phase_acc.value.to_unsigned()
        set_freq(dut, freqs[i // nsteps])

    log.info("Dumping data file")
    np.savez("results", phase=phase_out)

    TOLERANCE = 0.5  # in cents

    for i, f_target in enumerate(freqs):
        # Need to drop a few samples in front because of pipelining delay
        drop_samples = 3
        phase = np.unwrap(
            phase_out[i * nsteps + drop_samples : (i + 1) * nsteps],
            period=2**PHASE_ACC_WIDTH,
        )
        slope = np.polyfit(np.arange(phase.size), phase, 1)[0]
        f_hz = slope / 2**PHASE_ACC_WIDTH * CLK_FREQ_MHZ * 1e6
        err_cent = np.abs(1200 * np.log2(f_hz / f_target))
        log.info(f"Estimated error of {err_cent:.2f} cents at {f_target} Hz")
        assert err_cent < TOLERANCE, (
            f"Measured freq at {f_target} Hz did not meet tolerance of {TOLERANCE} cents"
        )
