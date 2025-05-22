library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use ieee.math_real.all;


entity sin_table is
    -- Produces positive integer sine LUT
    generic (
        ADDR_WIDTH: natural := 5;   --! Controls number of samples = 2**ADDR_WIDTH
        DATA_WIDTH: natural := 8    --! The width of the data - represents an integer in range [0, 2**8]
    );
    port (
        i_clk:  in std_logic;
        i_addr: in std_logic_vector(ADDR_WIDTH-1 downto 0);
        o_data: out std_logic_vector(DATA_WIDTH-1 downto 0)
    );
end sin_table;



architecture rtl of sin_table is
    constant NSAMPLES:  natural := 2**ADDR_WIDTH;
    type integer_array is array (0 to NSAMPLES-1) of integer;

    function generate_sine_lut(
        SAMPLEBW   : natural
    ) return integer_array is
        variable sine_table : integer_array;
        constant amplitude : real := 2.0**(SAMPLEBW - 1) - 1.0;
    begin
        for i in 0 to NSAMPLES-1 loop
            sine_table(i) := integer(amplitude * (1.0 + sin(2.0 * math_pi * real(i) / real(NSAMPLES))) / 2.0);
        end loop;
        return sine_table;
    end function;
    
    constant C_SIN_TABLE : integer_array := generate_sine_lut(DATA_WIDTH);
    
begin

    process (i_clk)
    begin
        if rising_edge(i_clk) then
            o_data <= std_logic_vector(to_signed(C_SIN_TABLE(to_integer(unsigned(i_addr))), DATA_WIDTH));
        end if;
    end process;

end architecture;
