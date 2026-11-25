import shutil
from dataclasses import dataclass
from pathlib import Path

import pytest
from cocotb_tools import runner

from .tb_utils import generics_to_env


@dataclass
class SimConfig:
    name: str
    toplevel: str
    sources: list[str]
    module: str
    generics: dict[str, int]


CONFIGS = [
    SimConfig(
        name="phase_acc",
        toplevel="phase_acc",
        sources=["src/phase_acc.vhd"],
        module="tests.test_phase_acc",
        generics={
            "FREQ_WIDTH": 25,
            "FREQ_FRAC": 11,
            "BASE_STEP_WIDTH": 18,
            "PHASE_ACC_WIDTH": 18,
            "INTERNAL_ACC_EXTRA_WIDTH": 16,
            "CLK_FREQ_MHZ": 100,
        },
    ),
    SimConfig(
        name="sine_18_13",
        toplevel="sine",
        sources=["src/wavetables/sine.vhd"],
        module="tests.test_sine",
        generics={
            "PHASE_ACC_WIDTH": 18,
            "LUT_INDEX_WIDTH": 13,
            "DATA_WIDTH": 14,
        },
    ),
    SimConfig(
        name="sine_16_10",
        toplevel="sine",
        sources=["src/wavetables/sine.vhd"],
        module="tests.test_sine",
        generics={
            "PHASE_ACC_WIDTH": 16,
            "LUT_INDEX_WIDTH": 10,
            "DATA_WIDTH": 12,
        },
    ),
    SimConfig(
        name="square",
        toplevel="square",
        sources=["src/wavetables/square.vhd"],
        module="tests.test_square",
        generics={
            "PHASE_ACC_WIDTH": 18,
            "DATA_WIDTH": 14,
        },
    ),
]


@pytest.mark.parametrize("cfg", CONFIGS, ids=lambda cfg: cfg.name)
def test_rtl(cfg: SimConfig):
    build_dir = Path("build") / cfg.name
    shutil.rmtree(build_dir, ignore_errors=True)

    run = runner.get_runner("ghdl")
    run.build(
        sources=cfg.sources,
        hdl_toplevel=cfg.toplevel,
        build_dir=build_dir,
    )

    run.test(
        hdl_toplevel=cfg.toplevel,
        test_module=cfg.module,
        parameters=cfg.generics,
        hdl_toplevel_lang="vhdl",
        build_dir=build_dir,
        extra_env=generics_to_env(cfg.generics),
        waves=True,
    )
