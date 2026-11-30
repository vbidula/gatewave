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
            "ACC_WIDTH": 32,
            "PHASE_ACC_WIDTH": 18,
        },
    ),
    SimConfig(
        name="sin_18_13",
        toplevel="sin",
        sources=["src/wavetables/sin.vhd"],
        module="tests.test_sin",
        generics={
            "PHASE_ACC_WIDTH": 18,
            "LUT_INDEX_WIDTH": 13,
            "DATA_WIDTH": 14,
        },
    ),
    SimConfig(
        name="sin_16_10",
        toplevel="sin",
        sources=["src/wavetables/sin.vhd"],
        module="tests.test_sin",
        generics={
            "PHASE_ACC_WIDTH": 16,
            "LUT_INDEX_WIDTH": 10,
            "DATA_WIDTH": 12,
        },
    ),
    SimConfig(
        name="sqr",
        toplevel="sqr",
        sources=["src/wavetables/sqr.vhd"],
        module="tests.test_sqr",
        generics={
            "PHASE_ACC_WIDTH": 18,
            "DATA_WIDTH": 14,
        },
    ),
    SimConfig(
        name="saw",
        toplevel="saw",
        sources=["src/wavetables/saw.vhd"],
        module="tests.test_saw",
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
        build_args=["--std=08"],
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
