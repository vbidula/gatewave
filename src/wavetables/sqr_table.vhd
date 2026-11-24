library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use ieee.math_real.all;


entity sqr_table is
    -- Produces square at +/- maximum amplitude
    -- TODO: zero frequency and therefore zero phase whould still produce DC in this wave, as opposed to other waves.
    --       I should add logic that overrides output to 0 (possibly without click) when the voice is off
    generic (
        -- Defaults designed for ramb36e1 to fit the wavetable in a single block.
        PHASE_ACC_WIDTH: positive := 18; -- Width of the input phase accumulator.
        DATA_WIDTH: positive := 14 -- Amplitude of the wave
    );
    port (
        i_clk:  in std_logic;
        i_rst: in std_logic;
        i_phase: in std_logic_vector(PHASE_ACC_WIDTH-1 downto 0);
        o_data: out std_logic_vector(DATA_WIDTH-1 downto 0)
    );
end sqr_table;



architecture rtl of sqr_table is
    constant SQR_AMPL : signed(DATA_WIDTH-1 downto 0) := ('0', others => '1');
    
begin
    sqr: process (i_clk)
    begin
        if i_phase(PHASE_ACC_WIDTH-1) = '0' then
            o_data <= std_logic_vector(SQR_AMPL);
        else
            o_data <= std_logic_vector(-SQR_AMPL);
        end if;
    end process;

end architecture;
