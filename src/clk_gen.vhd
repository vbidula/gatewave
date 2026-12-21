-- MMCM based clk gen for the core

library ieee;
context ieee.ieee_std_context;
library unisim;
use unisim.vcomponents.all;


entity clk_gen is
    generic (
        -- 100 MHz → VCO 1010.42 MHz → 45.1583 MHz
        CLKIN1_PERIOD: real := 10.0; --ns
        DIVCLK_DIVIDE: positive := 6;
        CLKFBOUT_MULT_F: real := 60.625;
        CLKOUT0_DIVIDE_F: real := 22.375
    );
    port (
        i_clk_100: in std_logic;
        i_rst: in std_logic;
        o_clk: out std_logic;
        o_locked: out std_logic
    );
end clk_gen;



architecture struct of clk_gen is
    signal clkfb, clk_unbuf: std_logic;
begin

    u_mmcm: MMCME2_BASE
        generic map (
            CLKIN1_PERIOD => CLKIN1_PERIOD,
            DIVCLK_DIVIDE => DIVCLK_DIVIDE,
            CLKFBOUT_MULT_F => CLKFBOUT_MULT_F,
            CLKOUT0_DIVIDE_F => CLKOUT0_DIVIDE_F
        )
        port map (
            CLKIN1 => i_clk_100,
            CLKFBOUT => clkfb,
            CLKFBIN => clkfb,
            CLKOUT0 => clk_unbuf,
            LOCKED => o_locked,
            RST => i_rst,
            PWRDWN => '0'
        );

    u_bufg: BUFG port map (I => clk_unbuf, O => o_clk);

end architecture;
