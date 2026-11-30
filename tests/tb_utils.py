import os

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

async def swipe_phase(dut, npoints: int) -> np.ndarray:
    phase_in = np.arange(npoints, dtype=np.int64)
    data_out = np.empty(npoints, dtype=np.int64)
    
    for i in range(npoints):
        await FallingEdge(dut.i_clk)
        dut.i_sample_tick.value = 1
        dut.i_phase.value = int(phase_in[i])
        await RisingEdge(dut.i_clk)
        await ReadOnly()
        data_out[i] = dut.o_data.value.to_signed()
    await FallingEdge(dut.i_clk)
    dut.i_sample_tick.value = 0
    return phase_in, data_out


def generics_to_env(generics: dict[str, int]) -> dict[str, str]:
    return {GENERIC_ENV_PREFIX + key: str(val) for key, val in generics.items()}


def generic(name: str) -> int:
    gen_ = os.environ.get(GENERIC_ENV_PREFIX + name)
    if gen_:
        return int(gen_)
    raise KeyError(f"The generic {name} is not defined in the environmental variables")


def sinad_sfdr(x: np.ndarray) -> tuple[float, float]:
    power = np.abs(np.fft.rfft(x)) ** 2
    sinad = 10 * np.log10(power[1] / np.sum(power[2:]))
    sfdr = 10 * np.log10(power[1] / np.max(power[2:]))
    return sinad, sfdr
