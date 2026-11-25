import os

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
