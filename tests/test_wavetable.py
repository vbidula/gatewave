import pytest
import shutil
import glob
from cocotb_test.simulator import run
from pathlib import Path

@pytest.fixture(autouse=True)
def move_waveform_files(request):
    yield
    for file in glob.glob("build/**/*.ghw", recursive=True):
        shutil.move(file, request.config.wave_dest / Path(file).name)

@pytest.mark.parametrize("toplevel, test_module", [
    ("sin_table", "test_sin_table"),
    # ("saw_table", "test_saw_table"),
])
def test_waveform(toplevel, test_module):
    run(
        toplevel=toplevel,
        module=test_module,
        simulator="ghdl",
        vhdl_sources=[str(Path("src") / "wavetables" / f"{toplevel}.vhd")],
        toplevel_lang="vhdl",
        waves=True,
        parameters={
            "PHASE_WIDTH": 13,
            "DATA_WIDTH": 14,
        },
        sim_build="build/tests",
    )