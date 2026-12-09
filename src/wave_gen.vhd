-- Latency: WAVE_GEN_LATENCY clocks (see synth_pkg).
-- i_wave_sel encodes 00 sin, 01 saw, 10 tri, 11 sqr

library ieee;
context ieee.ieee_std_context;
use work.synth_pkg.all;

entity wave_gen is
    generic (
        ACC_WIDTH: positive := 32; -- internal accumulator / tuning word
        PHASE_ACC_WIDTH: positive := 18; -- Width of the output phase accumulator.
        DATA_WIDTH: positive := 14; -- Width of amplitude of the wave
        SIN_LUT_INDEX_WIDTH: positive := 13 -- Width of the indices of a precalculated array with sin values
        );
    port (
        i_clk:  in std_logic;
        i_rst: in std_logic;
        i_valid: in std_logic;
        i_inc: in std_logic_vector(ACC_WIDTH-1 downto 0);
        i_wave_sel: in std_logic_vector(1 downto 0);
        o_data: out std_logic_vector(DATA_WIDTH-1 downto 0);
        o_valid: out std_logic
    );
end wave_gen;


architecture rtl of wave_gen is
    signal wave_sel_delayed: std_logic_vector(i_wave_sel'range);
    signal phase: std_logic_vector(PHASE_ACC_WIDTH-1 downto 0);
    signal phase_valid: std_logic;

    type wave_t is (WAVE_SIN, WAVE_SAW, WAVE_TRI, WAVE_SQR);
    type wave_data_t is array (wave_t) of std_logic_vector;
    type wave_valid_t is array (wave_t) of std_logic;

    signal wave_raw: wave_data_t(open)(DATA_WIDTH-1 downto 0);
    signal wave_delayed: wave_data_t(open)(DATA_WIDTH-1 downto 0);
    signal valid_raw: wave_valid_t;
    signal valid_delayed: wave_valid_t;

begin
    u_wave_sel_delay: entity work.pipeline_delay
        generic map(
            DATA_WIDTH => wave_sel_delayed'length,
            DELAY_CLK => PHASE_ACC_LATENCY + MAX_LATENCY
        )
        port map(
            i_clk => i_clk,
            i_rst => i_rst,
            i_data => i_wave_sel,
            i_valid => i_valid,
            o_data => wave_sel_delayed,
            o_valid => open
        );

    u_phase_acc: entity work.phase_acc
        generic map(
            ACC_WIDTH => ACC_WIDTH,
            PHASE_ACC_WIDTH => PHASE_ACC_WIDTH
        )
        port map(
            i_clk => i_clk,
            i_rst => i_rst,
            i_valid => i_valid,
            i_inc => i_inc,
            o_phase => phase,
            o_valid => phase_valid
        );

    u_sin: entity work.sin
        generic map(
            PHASE_ACC_WIDTH => PHASE_ACC_WIDTH,
            LUT_INDEX_WIDTH => SIN_LUT_INDEX_WIDTH,
            DATA_WIDTH => DATA_WIDTH
        )
        port map(
            i_clk => i_clk,
            i_rst => i_rst,
            i_valid => phase_valid,
            i_phase => phase,
            o_data => wave_raw(WAVE_SIN),
            o_valid => valid_raw(WAVE_SIN)
        );

    u_sin_delay: entity work.pipeline_delay
        generic map(
            DATA_WIDTH => DATA_WIDTH,
            DELAY_CLK => MAX_LATENCY - SIN_LATENCY
        )
        port map(
            i_clk => i_clk,
            i_rst => i_rst,
            i_data => wave_raw(WAVE_SIN),
            i_valid => valid_raw(WAVE_SIN),
            o_data => wave_delayed(WAVE_SIN),
            o_valid => valid_delayed(WAVE_SIN)
        );

    u_saw: entity work.saw
        generic map(
            PHASE_ACC_WIDTH => PHASE_ACC_WIDTH,
            DATA_WIDTH => DATA_WIDTH
        )
        port map(
            i_clk => i_clk,
            i_rst => i_rst,
            i_valid => phase_valid,
            i_phase => phase,
            o_data => wave_raw(WAVE_SAW),
            o_valid => valid_raw(WAVE_SAW)
        );

    u_saw_delay: entity work.pipeline_delay
        generic map(
            DATA_WIDTH => DATA_WIDTH,
            DELAY_CLK => MAX_LATENCY - SAW_LATENCY
        )
        port map(
            i_clk => i_clk,
            i_rst => i_rst,
            i_data => wave_raw(WAVE_SAW),
            i_valid => valid_raw(WAVE_SAW),
            o_data => wave_delayed(WAVE_SAW),
            o_valid => valid_delayed(WAVE_SAW)
        );

    u_tri: entity work.tri
        generic map(
            PHASE_ACC_WIDTH => PHASE_ACC_WIDTH,
            DATA_WIDTH => DATA_WIDTH
        )
        port map(
            i_clk => i_clk,
            i_rst => i_rst,
            i_valid => phase_valid,
            i_phase => phase,
            o_data => wave_raw(WAVE_TRI),
            o_valid => valid_raw(WAVE_TRI)
        );

    u_tri_delay: entity work.pipeline_delay
        generic map(
            DATA_WIDTH => DATA_WIDTH,
            DELAY_CLK => MAX_LATENCY - TRI_LATENCY
        )
        port map(
            i_clk => i_clk,
            i_rst => i_rst,
            i_data => wave_raw(WAVE_TRI),
            i_valid => valid_raw(WAVE_TRI),
            o_data => wave_delayed(WAVE_TRI),
            o_valid => valid_delayed(WAVE_TRI)
        );

    u_sqr: entity work.sqr
        generic map(
            PHASE_ACC_WIDTH => PHASE_ACC_WIDTH,
            DATA_WIDTH => DATA_WIDTH
        )
        port map(
            i_clk => i_clk,
            i_rst => i_rst,
            i_valid => phase_valid,
            i_phase => phase,
            o_data => wave_raw(WAVE_SQR),
            o_valid => valid_raw(WAVE_SQR)
        );

    u_sqr_delay: entity work.pipeline_delay
        generic map(
            DATA_WIDTH => DATA_WIDTH,
            DELAY_CLK => MAX_LATENCY - SQR_LATENCY
        )
        port map(
            i_clk => i_clk,
            i_rst => i_rst,
            i_data => wave_raw(WAVE_SQR),
            i_valid => valid_raw(WAVE_SQR),
            o_data => wave_delayed(WAVE_SQR),
            o_valid => valid_delayed(WAVE_SQR)
        );


    gen_wave_proc: process (i_clk)
    begin
        if rising_edge(i_clk) then
            case wave_sel_delayed is
                when "00" =>
                    o_data <= wave_delayed(WAVE_SIN);
                    o_valid <= valid_delayed(WAVE_SIN);
                when "01" =>
                    o_data <= wave_delayed(WAVE_SAW);
                    o_valid <= valid_delayed(WAVE_SAW);
                when "10" =>
                    o_data <= wave_delayed(WAVE_TRI);
                    o_valid <= valid_delayed(WAVE_TRI);
                when "11" =>
                    o_data <= wave_delayed(WAVE_SQR);
                    o_valid <= valid_delayed(WAVE_SQR);
                when others =>
                    o_data <= (others => '0');
                    o_valid <= '0';
            end case;

            if i_rst = '1' then 
                o_data <= (others => '0');
                o_valid <= '0';
            end if;
        end if;
    end process;
    

end architecture;