library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;


entity sin_table is
    generic (
        ADDR_WIDTH: natural := 5;
        DATA_WIDTH: natural := 8
    );
    port (
        i_clk:  in std_logic;
        i_addr: in std_logic_vector(ADDR_WIDTH-1 downto 0);
        o_data: out std_logic_vector(DATA_WIDTH-1 downto 0)
    );
end sin_table;



architecture rtl of sin_table is
    constant NSAMPLES:  natural := 2**ADDR_WIDTH;
    type t_sin_table is array (0 to NSAMPLES-1) of integer range -(2**(DATA_WIDTH-1)) to (2**(DATA_WIDTH-1)) - 1;
    
    constant C_SIN_TABLE : t_sin_table := (
        0, 25, 49, 71, 90, 106, 117, 125, 127, 125, 117, 106, 90, 71, 49,
        25, 0, -25, -49, -71, -90, -106, -117, -125, -127, -125, -117, -106,
        -90, -71, -49, -25
    );
    
begin

    process (i_clk)
    begin
        if rising_edge(i_clk) then
            o_data <= std_logic_vector(to_signed(C_SIN_TABLE(to_integer(unsigned(i_addr))), DATA_WIDTH));
        end if;
    end process;

end architecture;
