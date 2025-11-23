library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use ieee.math_real.all;

entity phase_acc is
    -- The phase accumulator receives the frequency and changes the phase accumulator
    -- step in real time to adjust to the new frequency. I will try to fit it in a single
    -- DSP48E2 for which the maximum bit widths of the A and B inputs are 25 and 18 bits 
    -- correspondingly.
    -- Step is calculated as FREQ * 2^PHASE_ACC_WIDTH / CLK_FREQ.
    -- The frequency input is a 25 bits wide fixed point number with 14 integer bits and
    -- 11 fractional bits. This should cover the frequency range with 0.0005 Hz precision.
    -- The second multiple is a constant and will be fit into 18 bits.
    -- The phase will not be reset when the new frequency comes in. To disable counter the 
    -- input frequency should be set to zero, but inactive voices should also be handled 
    -- later by disabling audio outputs (I guess).

    -- The calculated step in not necesserially an integer. It may be a fixed point number
    -- depending on the defined constant widths. For example, the full step has
    -- FREQ_WIDTH + BASE_STEP_WIDTH bitwidth (by default 25 and 18, maxed out for a DSP48E2).
    -- Out of 25 bits, 14 are integer part for the frequency and 11 are fractional.
    -- For step, any number of bits can be fractional - depends on the operating clock
    -- frequency. So the resulting step is something else, because also in this case
    -- we truncate at 18th MSB. But that does not matter, since in the end it gives us
    -- roughly enough increment to achieve the period of the desired wave frequency.
    generic (
        FREQ_WIDTH: positive := 25; -- Input frequency bit width, 14 bits integer and 11 bits fraction
        BASE_STEP_WIDTH: positive := 18; -- The bit width of the 2^PHASE_ACC_WIDTH / CLK_FREQ constant
        PHASE_ACC_WIDTH: positive := 18; -- Width of the output phase accumulator.
        INTERNAL_ACC_EXTRA_WIDTH: positive := 8; -- To reduce the error by truncation; for internal use only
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
    constant BASE_STEP_REAL : real := (2.0**PHASE_ACC_WIDTH) / (real(CLK_FREQ_MHZ) * 1.0e6);
    constant BASE_STEP : unsigned(BASE_STEP_WIDTH-1 downto 0) :=
        to_unsigned(integer(BASE_STEP_REAL * 2.0**BASE_STEP_WIDTH), BASE_STEP_WIDTH);
    signal phase_acc_reg: unsigned(PHASE_ACC_WIDTH+INTERNAL_ACC_EXTRA_WIDTH-1 downto 0);

begin
    assert PHASE_ACC_WIDTH+INTERNAL_ACC_EXTRA_WIDTH <= FREQ_WIDTH + BASE_STEP_WIDTH 
        report "PHASE_ACC_WIDTH + INTERNAL_ACC_EXTRA_WIDTH must be <= FREQ_WIDTH + BASE_STEP_WIDTH" severity failure;
    assert integer(BASE_STEP_REAL * 2.0**BASE_STEP_WIDTH) < 2**BASE_STEP_WIDTH 
        report "BASE_STEP overflows BASE_STEP_WIDTH" severity failure;

    o_phase_acc <= std_logic_vector(phase_acc_reg(
        phase_acc_reg'left downto phase_acc_reg'left-PHASE_ACC_WIDTH+1));

phase_acc_proc: process (i_clk)
    variable step: unsigned(FREQ_WIDTH+BASE_STEP_WIDTH-1 downto 0);
begin
    
    if rising_edge(i_clk)then
        if i_rst = '1' or unsigned(i_freq) = 0  then 
            phase_acc_reg <= (others => '0');
        else
            step := unsigned(i_freq) * BASE_STEP;
            phase_acc_reg <= phase_acc_reg + step(
                step'left downto step'left-phase_acc_reg'length+1);
        end if;
    end if;
end process;
    

end architecture;