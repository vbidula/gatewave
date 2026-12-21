import logging

import cocotb
import numpy as np

from .tb_utils import generic, receiver, reset, sinad_sfdr, start_clock

log = logging.getLogger(f"cocotb.{__name__}")


@cocotb.test()
async def gatewave_core_tb(dut):
    ACC_WIDTH = generic("ACC_WIDTH")
    DATA_WIDTH = generic("DATA_WIDTH")
    SLOT_WIDTH = 32
    SINAD_MIN = 105
    # exactly one sine period over NPOINTS samples: sinad_sfdr expects it in bin 1
    NPOINTS = 1024
    max_ampl = 2 ** (DATA_WIDTH - 1) - 1

    start_clock(dut)
    dut.i_inc.value = 2**ACC_WIDTH // NPOINTS
    dut.i_wave_sel.value = 0
    await reset(dut, cycles=2)

    # frame 0 sends the reset words, frame 1 the empty load at the first request
    datal_out, datar_out = await receiver(dut, NPOINTS + 2, DATA_WIDTH, SLOT_WIDTH)
    datal, datar = np.array(datal_out[2:]), np.array(datar_out[2:])

    np.testing.assert_equal(datal, datar, "left and right channels differ")
    assert np.max(np.abs(datal)) >= max_ampl - 1, (
        f"peak {np.max(np.abs(datal))}, expected about {max_ampl}"
    )
    sinad, _ = sinad_sfdr(datal)
    log.info(f"SINAD {sinad:.2f} dB")
    assert sinad >= SINAD_MIN, f"SINAD {sinad:.2f} dB below {SINAD_MIN} dB"
