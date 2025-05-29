use std.env.all;
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;


entity sin_table_tb is
end sin_table_tb;

architecture behavior of sin_table_tb is
    -- Constants for testing
    constant PHASE_WIDTH: natural := 8;
    constant DATA_WIDTH: natural := 8;

    -- Component declaration
    component sin_table
    generic (
        PHASE_WIDTH: natural;
        DATA_WIDTH: natural
    );
    port (
        i_clk:  in std_logic;
        i_phase: in std_logic_vector(PHASE_WIDTH-1 downto 0);
        o_data: out std_logic_vector(DATA_WIDTH-1 downto 0)
    );
end component;

    -- Signals
signal clk    : std_logic := '0';
signal phase   : std_logic_vector(PHASE_WIDTH-1 downto 0) := (others => '0');
signal data   : std_logic_vector(DATA_WIDTH-1 downto 0);

constant CLK_PERIOD: time := 10 ns;

begin
    -- Instantiate the sin_table
    uut: sin_table
    generic map (
        PHASE_WIDTH => PHASE_WIDTH,
        DATA_WIDTH => DATA_WIDTH
    )
    port map (
        i_clk => clk,
        i_phase => phase,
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
        for i in 0 to (2* 2**PHASE_WIDTH)-1 loop
            phase <= std_logic_vector(to_unsigned(i, PHASE_WIDTH));
            wait for CLK_PERIOD;
        end loop;

        -- Finish simulation
        -- End simulation after sweeping through all addresses
        stop;
    end process;
    
end behavior;