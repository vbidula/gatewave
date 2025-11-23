import pytest
import shutil
import glob
from cocotb_test.simulator import run
from pathlib import Path
import os

@pytest.fixture(autouse=True)
def move_waveform_files(request):
    yield
    for file in glob.glob("build/**/*.ghw", recursive=True):
        shutil.move(file, request.config.wave_dest / Path(file).name)
    for file in glob.glob("build/**/*.npy", recursive=True):
        shutil.move(file, request.config.arr_dest / Path(file).name)

@pytest.fixture(autouse=True)
def build_cleanup(request):
    yield
    for file in glob.glob("build/**/*.xml", recursive=True):
        os.remove(file)

# Waveform tests
@pytest.mark.parametrize("toplevel, test_module, PHASE_ACC_WIDTH, LUT_INDEX_WIDTH", [
    ("sin_table", "test_sin_table", 18, 13),
    # ("sin_table", "test_sin_table", 20, 6),
    # ("saw_table", "test_saw_table"),
])
def test_waveform(toplevel, test_module, PHASE_ACC_WIDTH, LUT_INDEX_WIDTH):
    run(
        toplevel=toplevel,
        module=test_module,
        simulator="ghdl",
        vhdl_sources=[str(Path("src") / "wavetables" / f"{toplevel}.vhd")],
        toplevel_lang="vhdl",
        waves=True,
        parameters={
            "PHASE_ACC_WIDTH": PHASE_ACC_WIDTH,
            "LUT_INDEX_WIDTH": LUT_INDEX_WIDTH,
            "DATA_WIDTH": 14,
        },
        extra_env={
            "DUT_PHASE_ACC_WIDTH": str(PHASE_ACC_WIDTH),
            "DUT_LUT_INDEX_WIDTH": str(LUT_INDEX_WIDTH),
            "DUT_DATA_WIDTH": "14",
        },
        sim_build="build/tests",
    )

# Phase accumulator tests
@pytest.mark.parametrize("toplevel, test_module, FREQ_WIDTH, BASE_STEP_WIDTH, PHASE_ACC_WIDTH, CLK_FREQ_MHZ", [
    ("phase_acc", "test_phase_acc", 25, 18, 18, 100),
])
def test_phase_acc(toplevel, test_module, FREQ_WIDTH, BASE_STEP_WIDTH, PHASE_ACC_WIDTH, CLK_FREQ_MHZ):
    run(
        toplevel=toplevel,
        module=test_module,
        simulator="ghdl",
        vhdl_sources=[str(Path("src") / f"{toplevel}.vhd")],
        toplevel_lang="vhdl",
        waves=True,
        parameters={
            "FREQ_WIDTH": FREQ_WIDTH,
            "BASE_STEP_WIDTH": BASE_STEP_WIDTH,
            "PHASE_ACC_WIDTH": PHASE_ACC_WIDTH,
            "CLK_FREQ_MHZ": CLK_FREQ_MHZ,
        },
        extra_env={
            "FREQ_WIDTH": str(FREQ_WIDTH),
            "BASE_STEP_WIDTH": str(BASE_STEP_WIDTH),
            "PHASE_ACC_WIDTH": str(PHASE_ACC_WIDTH),
            "CLK_FREQ_MHZ": str(CLK_FREQ_MHZ),
        },
        sim_build="build/tests",
    )
