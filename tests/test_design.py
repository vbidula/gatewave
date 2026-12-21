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
    marks: list[str]


CONFIGS = [
    SimConfig(
        name="phase_acc",
        toplevel="phase_acc",
        sources=["src/phase_acc.vhd"],
        module="tests.test_phase_acc",
        generics={
            "ACC_WIDTH": 32,
            "PHASE_ACC_WIDTH": 20,
        },
        marks=[],
    ),
    SimConfig(
        name="pipeline_delay_5",
        toplevel="pipeline_delay",
        sources=["src/pipeline_delay.vhd"],
        module="tests.test_pipeline_delay",
        generics={
            "DATA_WIDTH": 18,
            "DELAY_CLK": 5,
        },
        marks=[],
    ),
    SimConfig(
        name="pipeline_delay_1",
        toplevel="pipeline_delay",
        sources=["src/pipeline_delay.vhd"],
        module="tests.test_pipeline_delay",
        generics={
            "DATA_WIDTH": 18,
            "DELAY_CLK": 1,
        },
        marks=[],
    ),
    SimConfig(
        name="pipeline_delay_0",
        toplevel="pipeline_delay",
        sources=["src/pipeline_delay.vhd"],
        module="tests.test_pipeline_delay",
        generics={
            "DATA_WIDTH": 18,
            "DELAY_CLK": 0,
        },
        marks=[],
    ),
    SimConfig(
        name="sin_20_13",
        toplevel="sin",
        sources=["src/synth_pkg.vhd", "src/waveshapes/sin.vhd"],
        module="tests.test_sin",
        generics={
            "PHASE_ACC_WIDTH": 20,
            "LUT_INDEX_WIDTH": 13,
            "DATA_WIDTH": 18,
        },
        marks=["waves"],
    ),
    SimConfig(
        name="sin_16_10",
        toplevel="sin",
        sources=["src/synth_pkg.vhd", "src/waveshapes/sin.vhd"],
        module="tests.test_sin",
        generics={
            "PHASE_ACC_WIDTH": 16,
            "LUT_INDEX_WIDTH": 10,
            "DATA_WIDTH": 12,
        },
        marks=["waves"],
    ),
    SimConfig(
        name="sqr",
        toplevel="sqr",
        sources=["src/synth_pkg.vhd", "src/waveshapes/sqr.vhd"],
        module="tests.test_sqr",
        generics={
            "PHASE_ACC_WIDTH": 20,
            "DATA_WIDTH": 18,
        },
        marks=["waves"],
    ),
    SimConfig(
        name="saw",
        toplevel="saw",
        sources=["src/synth_pkg.vhd", "src/waveshapes/saw.vhd"],
        module="tests.test_saw",
        generics={
            "PHASE_ACC_WIDTH": 20,
            "DATA_WIDTH": 18,
        },
        marks=["waves"],
    ),
    SimConfig(
        name="tri",
        toplevel="tri",
        sources=["src/synth_pkg.vhd", "src/waveshapes/tri.vhd"],
        module="tests.test_tri",
        generics={
            "PHASE_ACC_WIDTH": 20,
            "DATA_WIDTH": 18,
        },
        marks=["waves"],
    ),
    SimConfig(
        name="i2s_master",
        toplevel="i2s_master",
        sources=[
            "src/synth_pkg.vhd",
            "src/i2s_master.vhd",
        ],
        module="tests.test_i2s_master",
        generics={
            "DATA_WIDTH": 18,
            "MCLK_RATIO": 256,
            "SLOT_WIDTH": 32,
        },
        marks=["bus"],
    ),
    SimConfig(
        name="wave_gen",
        toplevel="wave_gen",
        sources=[
            "src/synth_pkg.vhd",
            "src/pipeline_delay.vhd",
            "src/phase_acc.vhd",
            "src/waveshapes/sin.vhd",
            "src/waveshapes/saw.vhd",
            "src/waveshapes/tri.vhd",
            "src/waveshapes/sqr.vhd",
            "src/wave_gen.vhd",
        ],
        module="tests.test_wave_gen",
        generics={
            "ACC_WIDTH": 32,
            "PHASE_ACC_WIDTH": 20,
            "DATA_WIDTH": 18,
            "SIN_LUT_INDEX_WIDTH": 13,
        },
        marks=[],
    ),
    SimConfig(
        name="gatewave_core",
        toplevel="gatewave_core",
        sources=[
            "src/synth_pkg.vhd",
            "src/pipeline_delay.vhd",
            "src/phase_acc.vhd",
            "src/waveshapes/sin.vhd",
            "src/waveshapes/saw.vhd",
            "src/waveshapes/tri.vhd",
            "src/waveshapes/sqr.vhd",
            "src/wave_gen.vhd",
            "src/i2s_master.vhd",
            "src/gatewave_core.vhd",
        ],
        module="tests.test_gatewave_core",
        generics={
            "ACC_WIDTH": 32,
            "PHASE_ACC_WIDTH": 20,
            "DATA_WIDTH": 18,
            "SIN_LUT_INDEX_WIDTH": 13,
        },
        marks=[],
    ),
]


@pytest.mark.parametrize(
    "cfg",
    [
        pytest.param(
            c, marks=[getattr(pytest.mark, mark) for mark in c.marks], id=c.name
        )
        for c in CONFIGS
    ],
)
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
