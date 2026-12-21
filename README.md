FPGA sound synthesizer in VHDL from scratch with simulation tests 
in GHDL + cocotb. Implemented on PYNQ-Z2.

What's already implemented:
* Wave modules -- sawtooth, triangle, square and sine (on bram with linear interpolation)
* Phase accumulator with wave selection
* I2S driver

What's coming:
* Control and status registers for external control
* ASDR envelopes
* Multiple voices and mixer
* Filters
