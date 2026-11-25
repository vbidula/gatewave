library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use ieee.math_real.all;

entity phase_acc is
    -- The phase accumulator receives the frequency and changes the phase accumulator
    -- step in real time to adjust to the new frequency. I will try to fit it in a single
    -- DSP48E1 for which the maximum bit widths of the A and B inputs are 25 and 18 bits
    -- correspondingly.
    -- Step is calculated as FREQ * 2^PHASE_ACC_WIDTH / CLK_FREQ.
    -- The frequency input is a FREQ_WIDTH bits wide fixed point number with FREQ_FRAC
    -- fractional bits (by default 25 bits: 14 integer and 11 fractional). This should cover
    -- the frequency range with 0.0005 Hz precision.
    -- The second multiple is a constant and will be fit into BASE_STEP_WIDTH bits.
    -- The phase will not be reset when the new frequency comes in. Setting the input
    -- frequency to zero stops the counter and resets the phase to zero, but inactive voices
    -- should also be handled later by disabling audio outputs (I guess).

    -- The calculated step is not necesserially an integer. It is a fixed point number
    -- depending on the defined constant widths. The full step has
    -- FREQ_WIDTH + BASE_STEP_WIDTH bitwidth (by default 25 and 18, maxed out for a DSP48E1)
    -- and FREQ_FRAC + BASE_STEP_FRAC fractional bits. BASE_STEP is scaled at elaboration
    -- (BASE_STEP_FRAC) to use the whole BASE_STEP_WIDTH, which depends on the operating clock
    -- frequency, to minimize its rounding error. The step is then shifted so that its binary
    -- point aligns with the internal accumulator, which keeps INTERNAL_ACC_EXTRA_WIDTH
    -- fractional bits below the output phase to reduce the truncation error. The output is
    -- the top PHASE_ACC_WIDTH bits of the internal accumulator.
    generic (
        FREQ_WIDTH: positive := 25; -- Input frequency bit width, by default 14 bits integer and 11 bits fraction
        FREQ_FRAC: natural := 11; -- binary point
        BASE_STEP_WIDTH: positive := 18; -- The bit width of the 2^PHASE_ACC_WIDTH / CLK_FREQ constant, scaled to use all bits
        PHASE_ACC_WIDTH: positive := 18; -- Width of the output phase accumulator.
        INTERNAL_ACC_EXTRA_WIDTH: positive := 16; -- To reduce the error by truncation; for internal use only
        CLK_FREQ_MHZ: positive := 100  
        );
    port (
        i_clk:  in std_logic;
        i_rst: in std_logic;
        i_freq: in std_logic_vector(FREQ_WIDTH-1 downto 0);
        o_phase_acc: out std_logic_vector(PHASE_ACC_WIDTH-1 downto 0)
    );
end phase_acc;



architecture rtl of phase_acc is
    -- BASE_STEP: how many output LSBs the phase advances per clock cycle, per 1 Hz
    constant BASE_STEP_REAL : real := (2.0**PHASE_ACC_WIDTH) / (real(CLK_FREQ_MHZ) * 1.0e6);
    -- BASE_STEP_FRAC: total number of fractional bits in BASE_STEP; includes temporary 
    --                 BASE_STEP scaling to utilize the whole bit width and reduce rounding error
    constant BASE_STEP_FRAC: natural := BASE_STEP_WIDTH - integer(floor(log2(BASE_STEP_REAL))) - 1;
    constant BASE_STEP : unsigned(BASE_STEP_WIDTH-1 downto 0) :=
        to_unsigned(integer(BASE_STEP_REAL * 2.0**(BASE_STEP_FRAC)), BASE_STEP_WIDTH);
    signal phase_acc_reg: unsigned(PHASE_ACC_WIDTH+INTERNAL_ACC_EXTRA_WIDTH-1 downto 0);

begin
    assert INTERNAL_ACC_EXTRA_WIDTH <= FREQ_FRAC + BASE_STEP_FRAC 
        report "step shift is negative" severity failure;
    assert integer(BASE_STEP_REAL * 2.0**BASE_STEP_FRAC) < 2**BASE_STEP_WIDTH 
        report "BASE_STEP overflows BASE_STEP_FRAC" severity failure;

    o_phase_acc <= std_logic_vector(phase_acc_reg(
        phase_acc_reg'left downto phase_acc_reg'left-PHASE_ACC_WIDTH+1));

phase_acc_proc: process (i_clk)
    variable step: unsigned(FREQ_WIDTH+BASE_STEP_WIDTH-1 downto 0);
begin
    
    if rising_edge(i_clk) then
        if i_rst = '1' or unsigned(i_freq) = 0  then 
            phase_acc_reg <= (others => '0');
        else
            step := unsigned(i_freq) * BASE_STEP;
            
            phase_acc_reg <= phase_acc_reg + resize(
                shift_right(step, BASE_STEP_FRAC + FREQ_FRAC - INTERNAL_ACC_EXTRA_WIDTH),
                PHASE_ACC_WIDTH + INTERNAL_ACC_EXTRA_WIDTH
            );
            
        end if;
    end if;
end process;
    

end architecture;