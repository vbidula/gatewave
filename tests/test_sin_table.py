import cocotb
import numpy as np
import logging
from cocotb.triggers import RisingEdge

from .tb_utils import start_clock, reset, generic

log = logging.getLogger(f"cocotb.{__name__}")

def sinad_sfdr(x: np.ndarray):
    power = np.abs(np.fft.rfft(x))**2
    sinad = 10 * np.log10(power[1] / np.sum(power[2:]))
    sfdr = 10 * np.log10(power[1] / np.max(power[2:]))
    return sinad, sfdr

@cocotb.test()
async def sin_table_tb(dut):
    clk = start_clock(dut)
    
    await reset(dut)

    assert dut.o_data.value == 0, f"rst did not reset output data"

    PHASE_ACC_WIDTH = generic("PHASE_ACC_WIDTH")
    DATA_WIDTH = generic("DATA_WIDTH")
    LUT_INDEX_WIDTH = generic("LUT_INDEX_WIDTH")

    frac_width = PHASE_ACC_WIDTH - LUT_INDEX_WIDTH


    npoints = 2**PHASE_ACC_WIDTH
    data_out = np.empty(npoints, dtype=np.int32) # because data is 14 bit signed
    phase_in = np.arange(npoints, dtype=np.int32)

    dut.i_phase.value = int(phase_in[0])

    for i in range(npoints):
        await RisingEdge(dut.i_clk)
        data_out[i] = dut.o_data.value.to_signed()
        if i + 1 < npoints:
            dut.i_phase.value = int(phase_in[i+1])

    log.info("Dumping data file")
    np.savez("results", phase=phase_in, data_out=data_out)

    max_ampl = 2**(DATA_WIDTH - 1) - 1
    interp_err = max_ampl * (np.pi / 2**LUT_INDEX_WIDTH)**2 / 2 # in lsbs
    # exact values estimated from firmware bounds from table rounding, interpolation and truncation
    err_lo, err_hi = -1.5 - interp_err, 0.5 + interp_err
    err = data_out[1:] - max_ampl * np.sin(phase_in[:-1] / npoints * 2 * np.pi)
    assert (
        np.min(err) >= err_lo and np.max(err) <= err_hi
    ), (f"The error of the generated wave min = {np.min(err):.2f} and max = {np.max(err):.2f}"  
        f"is not within the expected bounds {err_lo} LSB < err < {err_hi} LSB")

    sine_ideal = np.round(max_ampl * np.sin(np.arange(npoints) / npoints * 2 * np.pi))
    sinad_ideal, sfdr_ideal = sinad_sfdr(sine_ideal)
    sinad, sfdr = sinad_sfdr(data_out)

    TOLERANCE = 3 # dB

    log.info(f"SINAD measured {sinad:.2f} dB vs ideal {sinad_ideal:.2f} dB")
    assert (
        sinad_ideal - sinad < TOLERANCE
    ), f"The measured SINAD is not within the tolerance of {TOLERANCE} dB"

    log.info(f"SFDR measured {sfdr:.2f} dB vs ideal {sfdr_ideal:.2f} dB")
    if sfdr_ideal - sfdr > TOLERANCE:
        log.warning(f"SFDR measured is not within the tolerance of {TOLERANCE} dB")

    log.info(f"Truncation bias {np.mean(data_out):.2f} LSB")
