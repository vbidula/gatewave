library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

--library work;
--use work.sin_table.sin_table;

entity tb_sin_table is
end tb_sin_table;

architecture behavior of tb_sin_table is
    -- Constants for testing
    constant ADDR_WIDTH: natural := 5;
    constant DATA_WIDTH: natural := 8;

    -- Component declaration
    component sin_table
    generic (
        ADDR_WIDTH: natural;
        DATA_WIDTH: natural
    );
    port (
        i_clk:  in std_logic;
        i_addr: in std_logic_vector(ADDR_WIDTH-1 downto 0);
        o_data: out std_logic_vector(DATA_WIDTH-1 downto 0)
    );
end component;

    -- Signals
signal clk    : std_logic := '0';
signal addr   : std_logic_vector(ADDR_WIDTH-1 downto 0) := (others => '0');
signal data   : std_logic_vector(DATA_WIDTH-1 downto 0);

constant CLK_PERIOD: time := 10 ns;

begin
    -- Instantiate the sin_table
    uut: sin_table
    generic map (
        ADDR_WIDTH => ADDR_WIDTH,
        DATA_WIDTH => DATA_WIDTH
    )
    port map (
        i_clk => clk,
        i_addr => addr,
        o_data => data
    );

    -- Clock generation
    clk_process: process
    begin
        while true loop
            clk <= '0';
            wait for CLK_PERIOD / 2;
            clk <= '1';
            wait for CLK_PERIOD / 2;
        end loop;
    end process;


    -- Stimulus process
    stimulus_process: process
    begin
        -- Sweep through all possible addresses
        for i in 0 to (2**ADDR_WIDTH)-1 loop
            addr <= std_logic_vector(to_unsigned(i, ADDR_WIDTH));
            wait for CLK_PERIOD;
        end loop;

        -- Finish simulation
        -- End simulation after sweeping through all addresses
        wait;
    end process;

end behavior;