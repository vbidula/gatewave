import os

import numpy as np
from cocotb.clock import Clock
from cocotb.triggers import ClockCycles

CLK_PERIOD_NS = 10
GENERIC_ENV_PREFIX = "GENERIC_"


def start_clock(dut) -> Clock:
    clk = Clock(dut.i_clk, CLK_PERIOD_NS, unit="ns")
    clk.start(start_high=False)
    return clk


async def reset(dut, cycles: int = 2) -> None:
    dut.i_rst.value = 1
    await ClockCycles(dut.i_clk, cycles)
    dut.i_rst.value = 0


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
