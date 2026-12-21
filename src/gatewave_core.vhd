-- Audio path: i2s_master requests a sample per frame, wave_gen answers it.
-- Mono for now: the same sample goes to both channels.

library ieee;
context ieee.ieee_std_context;
use work.synth_pkg.all;

entity gatewave_core is
    generic (
        ACC_WIDTH: positive := 32;
        PHASE_ACC_WIDTH: positive := 20;
        DATA_WIDTH: positive := 18;
        SIN_LUT_INDEX_WIDTH: positive := 13
    );
    port (
        i_clk: in std_logic;
        i_rst: in std_logic;
        i_inc: in std_logic_vector(ACC_WIDTH-1 downto 0);
        i_wave_sel: in std_logic_vector(1 downto 0);
        o_bclk: out std_logic;
        o_lrclk: out std_logic;
        o_sdata: out std_logic;
        o_mclk: out std_logic
    );
end gatewave_core;


architecture struct of gatewave_core is
    signal sample_req: std_logic;
    signal sample: std_logic_vector(DATA_WIDTH-1 downto 0);
    signal sample_valid: std_logic;
begin
    assert WAVE_GEN_LATENCY < CLKS_PER_SAMPLE report "Sample path does not fit in one frame" severity failure;

    u_wave_gen: entity work.wave_gen
        generic map(
            ACC_WIDTH => ACC_WIDTH,
            PHASE_ACC_WIDTH => PHASE_ACC_WIDTH,
            DATA_WIDTH => DATA_WIDTH,
            SIN_LUT_INDEX_WIDTH => SIN_LUT_INDEX_WIDTH
        )
        port map(
            i_clk => i_clk,
            i_rst => i_rst,
            i_valid => sample_req,
            i_inc => i_inc,
            i_wave_sel => i_wave_sel,
            o_data => sample,
            o_valid => sample_valid
        );

    u_i2s_master: entity work.i2s_master
        generic map(
            DATA_WIDTH => DATA_WIDTH
        )
        port map(
            i_clk => i_clk,
            i_rst => i_rst,
            i_valid => sample_valid,
            i_ldata => sample,
            i_rdata => sample,
            o_bclk => o_bclk,
            o_lrclk => o_lrclk,
            o_sdata => o_sdata,
            o_mclk => o_mclk,
            o_sample_req => sample_req
        );
end architecture;
