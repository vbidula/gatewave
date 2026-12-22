-- Blinks an LED from the core clock: proves the clock runs and reset was released.
-- Toggles every 2**(COUNTER_WIDTH-1) clocks (~1.35 Hz blink at 45.1584 MHz).

library ieee;
context ieee.ieee_std_context;
use ieee.numeric_std_unsigned.all;

entity heartbeat is
    generic (
        COUNTER_WIDTH: positive := 25
    );
    port (
        i_clk: in std_logic;
        i_rst: in std_logic;
        o_led: out std_logic
    );
end heartbeat;


architecture rtl of heartbeat is
    signal counter: std_logic_vector(COUNTER_WIDTH-1 downto 0);
begin
    o_led <= counter(counter'high);

    heartbeat_proc: process (i_clk)
    begin
        if rising_edge(i_clk) then
            counter <= counter + 1;
            if i_rst then
                counter <= (others => '0');
            end if;
        end if;
    end process;
end architecture;
