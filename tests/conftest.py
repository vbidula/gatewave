from pathlib import Path
import os


def pytest_configure(config):
    config.wave_dest = Path("waves")
    config.wave_dest.mkdir(exist_ok=True)
    config.arr_dest = Path("waves/arrays")
    config.arr_dest.mkdir(exist_ok=True)
    os.environ["COCOTB_LOG_LEVEL"] = "DEBUG"