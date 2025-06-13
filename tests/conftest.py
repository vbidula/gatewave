from pathlib import Path

def pytest_configure(config):
    config.wave_dest = Path("waves")
    config.wave_dest.mkdir(exist_ok=True)