library ieee;
context ieee.ieee_std_context;

package synth_pkg is
    constant CLK_FREQ_HZ: positive := 45_158_400;
    constant SMPL_FREQ_HZ: positive := 44_100;
    constant CLKS_PER_SAMPLE: positive := CLK_FREQ_HZ / SMPL_FREQ_HZ;

    -- Pipeline latencies in clocks (i_valid -> o_valid).
    constant PHASE_ACC_LATENCY: positive := 1;

    constant SIN_LATENCY: positive := 3; -- BRAM read, DSP multiply, output
    constant SAW_LATENCY: positive := 1;
    constant SQR_LATENCY: positive := 1;
    constant TRI_LATENCY: positive := 1;
    constant MAX_LATENCY: positive := SIN_LATENCY;

    constant WAVE_GEN_LATENCY: positive := PHASE_ACC_LATENCY + MAX_LATENCY + 1;

end package;
