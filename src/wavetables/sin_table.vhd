library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use ieee.math_real.all;


entity sin_table is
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
end sin_table;



architecture rtl of sin_table is
    constant ADDR_WIDTH: natural := PHASE_WIDTH - 2;
    constant NSAMPLES: natural := 2**ADDR_WIDTH;
    type signed_array is array (0 to NSAMPLES-1) of signed(DATA_WIDTH-1 downto 0);

    function generate_sine_lut(
        SAMPLEBW: natural
    ) return signed_array is
        variable sine_table : signed_array;
        constant amplitude : real := 2.0**(SAMPLEBW - 1) - 1.0;
    begin
        for i in 0 to NSAMPLES-1 loop
            sine_table(i) := to_signed(integer(amplitude * (sin(math_pi * real(i) / real(NSAMPLES) / 2.0))), SAMPLEBW);
        end loop;
        return sine_table;
    end function;
    
    constant CONST_SIN_TABLE: signed_array := generate_sine_lut(DATA_WIDTH);

    
begin

    process (i_clk)
            variable quadrant : std_logic_vector(1 downto 0);
            variable addr     : unsigned(ADDR_WIDTH - 1 downto 0);
            variable sine_val : signed(DATA_WIDTH-1 downto 0);
    begin
        if rising_edge(i_clk) then
            quadrant := i_phase(PHASE_WIDTH-1 downto PHASE_WIDTH-2);
            
            addr := unsigned(i_phase(PHASE_WIDTH-3 downto 0));
            case quadrant is
                when "00" => sine_val := CONST_SIN_TABLE(to_integer(addr));
                when "01" => sine_val :=  CONST_SIN_TABLE(integer(NSAMPLES - 1) - to_integer(addr));
                when "10" => sine_val :=  - CONST_SIN_TABLE(to_integer(addr));
                when others => sine_val :=  - CONST_SIN_TABLE(integer(NSAMPLES - 1) - to_integer(addr));
            end case;

            o_data <= std_logic_vector(sine_val);
        end if;
    end process;

end architecture;
