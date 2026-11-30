-- Naive square driven by the phase MSB.
-- Range: exactly +/-(2^(DATA_WIDTH-1)-1) (symmetric, 14 bits: +/-8191), never the minimum code.
-- Phase 0: +max for the first half period, -max for the second.

library ieee;
context ieee.ieee_std_context;

entity sqr is
    -- Produces square at +/- maximum amplitude
    generic (
        PHASE_ACC_WIDTH: positive := 18; -- Width of the input phase accumulator.
        DATA_WIDTH: positive := 14
    );
    port (
        i_clk:  in std_logic;
        i_rst: in std_logic;
        i_sample_tick: in std_logic;
        i_phase: in std_logic_vector(PHASE_ACC_WIDTH-1 downto 0);
        o_data: out std_logic_vector(DATA_WIDTH-1 downto 0)
    );
end sqr;



architecture rtl of sqr is
    constant AMPL : signed(DATA_WIDTH-1 downto 0) := ('0', others => '1');
    
begin
    generate_sqr_proc: process (i_clk)
    begin
        if rising_edge(i_clk) then
            if i_rst = '1' then
                o_data <= (others => '0');
            elsif i_sample_tick = '1' then
                if i_phase(PHASE_ACC_WIDTH-1) = '0' then
                    o_data <= std_logic_vector(AMPL);
                else
                    o_data <= std_logic_vector(-AMPL);
                end if;
            end if;
        end if;
    end process;

end architecture;
