import os


def pytest_configure(config):
    os.environ["COCOTB_LOG_LEVEL"] = "INFO"
    os.environ["GPI_LOG_LEVEL"] = "ERROR"
    os.environ["COCOTB_ANSI_OUTPUT"] = "1"
