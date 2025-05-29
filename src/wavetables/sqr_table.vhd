library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use ieee.math_real.all;


entity sqr_table is
    -- Produces signed integer sine stored in BRAM. Only 1/4 period is stored; the other 
    -- values are derived from symmentry.
    generic (
        PHASE_WIDTH: natural := 5;
        DATA_WIDTH: natural := 8
    );
    port (
        i_clk:  in std_logic;
        i_phase: in std_logic_vector(PHASE_WIDTH-1 downto 0);
        o_data: out std_logic_vector(DATA_WIDTH-1 downto 0)
    );
end sqr_table;



architecture rtl of sqr_table is
    -- constant MAX_VALUE: std_logic_vector(DATA_WIDTH - 1 downto 0) := ('0', others => '1');
    -- constant MIN_VALUE: std_logic_vector(DATA_WIDTH - 1 downto 0) := (others => '1');
    constant MAX_VALUE : std_logic_vector(DATA_WIDTH - 1 downto 0) :=
    std_logic_vector(to_unsigned(2**(DATA_WIDTH - 1) - 1, DATA_WIDTH));

    constant MIN_VALUE : std_logic_vector(DATA_WIDTH - 1 downto 0) :=
        std_logic_vector(to_signed(- (2**(DATA_WIDTH - 1) - 1), DATA_WIDTH));
begin

    process (i_clk)
            variable sign : std_logic;
    begin
        if rising_edge(i_clk) then
            sign := i_phase(PHASE_WIDTH-1);
            
            case sign is
                when '0' => o_data <= MAX_VALUE;
                when '1' => o_data <= MIN_VALUE;
                when others => o_data <= (others => '0'); 
            end case;


        end if;
    end process;

end architecture;
