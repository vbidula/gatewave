import os
import re
from pathlib import Path

import numpy as np
from cocotb.clock import Clock
from cocotb.triggers import ClockCycles, FallingEdge, ReadOnly, RisingEdge

CLK_PERIOD_NS = 22.144
GENERIC_ENV_PREFIX = "GENERIC_"


def start_clock(dut) -> Clock:
    clk = Clock(dut.i_clk, CLK_PERIOD_NS, unit="ns")
    clk.start(start_high=False)
    return clk


async def sample_tick(dut, period: int = 4):
    while True:
        await ClockCycles(dut.i_clk, period - 1)
        dut.i_sample_tick.value = 1
        await ClockCycles(dut.i_clk, 1)
        dut.i_sample_tick.value = 0


async def reset(dut, cycles: int = 1) -> None:
    if cycles < 1:
        raise ValueError("Reset must be held for at least one cycle")
    await FallingEdge(dut.i_clk)
    dut.i_rst.value = 1
    await ClockCycles(dut.i_clk, cycles)
    await FallingEdge(dut.i_clk)
    dut.i_rst.value = 0


async def swipe_phase(dut, npoints: int, latency: int) -> np.ndarray:
    # A 1-register module shows its output on the edge that captures the input,
    # so the output for phase_in[i] is read latency - 1 clocks later.
    # The first latency - 1 reads are pipeline fill (o_valid = 0, may hold 'U'),
    # so they are skipped.
    phase_in = np.arange(npoints, dtype=np.int64)
    data_out = np.empty(npoints, dtype=np.int64)

    for i in range(npoints + latency - 1):
        await FallingEdge(dut.i_clk)
        if i < npoints:
            dut.i_valid.value = 1
            dut.i_phase.value = int(phase_in[i])
        else:
            dut.i_valid.value = 0  # flush the pipeline
        await RisingEdge(dut.i_clk)
        await ReadOnly()
        if i >= latency - 1:
            data_out[i - (latency - 1)] = dut.o_data.value.to_signed()
    await FallingEdge(dut.i_clk)
    dut.i_valid.value = 0
    return phase_in, data_out


def generics_to_env(generics: dict[str, int]) -> dict[str, str]:
    return {GENERIC_ENV_PREFIX + key: str(val) for key, val in generics.items()}


def generic(name: str) -> int:
    gen_ = os.environ.get(GENERIC_ENV_PREFIX + name)
    if gen_:
        return int(gen_)
    raise KeyError(f"The generic {name} is not defined in the environmental variables")


def vhdl_constant(name: str, path: str = "src/synth_pkg.vhd") -> int:
    # path is relative to the repo root; cocotb runs from build/<cfg>
    text = (Path(__file__).parents[1] / path).read_text()
    match = re.search(
        rf"constant\s+{name}\s*:\s*\w+\s*:=\s*(\d(?:_?\d)*)\s*;", text, re.IGNORECASE
    )
    if match:
        return int(match.group(1))
    raise KeyError(f"Constant {name} not found in {path}")


async def receiver(
    dut,
    npoints: int,
    data_width: int,
    slot_width: int,
):
    # decodes I2S frames from o_bclk/o_lrclk/o_sdata into signed L/R samples
    DATA_SHIFT = slot_width - data_width - 1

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

            if odata >> (data_width - 1):
                odata -= 1 << data_width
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


def sinad_sfdr(x: np.ndarray) -> tuple[float, float]:
    power = np.abs(np.fft.rfft(x)) ** 2
    sinad = 10 * np.log10(power[1] / np.sum(power[2:]))
    sfdr = 10 * np.log10(power[1] / np.max(power[2:]))
    return sinad, sfdr
