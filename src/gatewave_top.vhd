-- Board top for PYNQ-Z2: PS clock/reset in, codec I2S and LEDs out.
-- Wiring only: clk_gen -> rst_sync -> gatewave_core + heartbeat.
-- o_led(0) blinks when the core clock runs out of reset, o_led(1) is MMCM locked.
-- o_codec_addr sets the ADAU1761 I2C address pins: "11" -> 0x3B (PYNQ driver address).

library ieee;
use ieee.std_logic_1164.all;

entity gatewave_top is
    port (
        i_clk_100: in std_logic; -- PS FCLK_CLK0
        i_rst_n: in std_logic; -- PS FCLK_RESET0_N
        o_bclk: out std_logic;
        o_lrclk: out std_logic;
        o_sdata: out std_logic;
        o_mclk: out std_logic;
        o_led: out std_logic_vector(1 downto 0);
        o_codec_addr: out std_logic_vector(1 downto 0)
    );
end gatewave_top;


architecture struct of gatewave_top is
    -- round(440 * 2**32 / fs), fs = 45.158287 MHz / 1024 (MMCM output)
    constant INC_440HZ: std_logic_vector(31 downto 0) := x"028DE3A5";

    signal clk: std_logic;
    signal locked: std_logic;
    signal rst: std_logic;
    signal mmcm_rst: std_logic;
    signal not_locked: std_logic;
begin
    mmcm_rst <= not i_rst_n;
    not_locked <= not locked;

    o_led(1) <= locked;
    o_codec_addr <= "11";

    u_clk_gen: entity work.clk_gen
        port map(
            i_clk_100 => i_clk_100,
            i_rst => mmcm_rst,
            o_clk => clk,
            o_locked => locked
        );

    u_rst_sync: entity work.rst_sync
        port map(
            i_clk => clk,
            i_arst => not_locked,
            o_rst => rst
        );

    u_core: entity work.gatewave_core
        port map(
            i_clk => clk,
            i_rst => rst,
            i_inc => INC_440HZ,
            i_wave_sel => "00",
            o_bclk => o_bclk,
            o_lrclk => o_lrclk,
            o_sdata => o_sdata,
            o_mclk => o_mclk
        );

    u_heartbeat: entity work.heartbeat
        port map(
            i_clk => clk,
            i_rst => rst,
            o_led => o_led(0)
        );
end architecture;
