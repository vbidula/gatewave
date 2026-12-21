-- I2S master for communication with the PYNQ Z2 audio codec.

library ieee;
context ieee.ieee_std_context;
use ieee.numeric_std_unsigned.all;
use work.synth_pkg.all;
use IEEE.math_real.all;

entity i2s_master is
    generic (
        DATA_WIDTH: positive := 18;
        MCLK_RATIO: positive := 256;
        SLOT_WIDTH: positive := 32
    );
    port (
        i_clk: in std_logic;
        i_rst: in std_logic;
        i_valid: in std_logic;
        i_ldata: in std_logic_vector(DATA_WIDTH-1 downto 0);
        i_rdata: in std_logic_vector(DATA_WIDTH-1 downto 0);
        o_bclk: out std_logic;
        o_lrclk: out std_logic;
        o_sdata: out std_logic;
        o_mclk: out std_logic;
        o_sample_req: out std_logic -- one clk pulse per frame, right after the sample is loaded

    );
end i2s_master;


architecture rtl of i2s_master is
    constant CLKS_PER_BIT: integer := CLKS_PER_SAMPLE / (2 * SLOT_WIDTH);
    constant CLKS_PER_MCLK: integer := CLKS_PER_SAMPLE / MCLK_RATIO;
    constant CLK_CNTR_WIDTH: positive := positive(log2(real(CLKS_PER_SAMPLE)));
    constant LRCLK_BIT: natural := CLK_CNTR_WIDTH - 1;
    constant BCLK_BIT: natural := positive(log2(real(CLKS_PER_BIT))) - 1;
    constant MCLK_BIT: natural := positive(log2(real(CLKS_PER_MCLK))) - 1;

    -- written at i_valid
    signal lword_reg: std_logic_vector(SLOT_WIDTH-1 downto 0);
    signal rword_reg: std_logic_vector(SLOT_WIDTH-1 downto 0);
    -- sampled by master just before the new transfer loop
    signal lword_out: std_logic_vector(0 to SLOT_WIDTH-1);
    signal rword_out: std_logic_vector(0 to SLOT_WIDTH-1);

    signal clock_counter: std_logic_vector(CLK_CNTR_WIDTH-1 downto 0);
    -- One more bit because we're running the same counter for L and R
    -- The extra bit becomes the LR channel seletor for data transfer
    signal bit_addr_lr: std_logic_vector(LRCLK_BIT downto BCLK_BIT+1);
begin
    assert CLK_FREQ_HZ mod SMPL_FREQ_HZ = 0 report "CLKS_PER_SAMPLE must be an intteger value" severity failure;
    assert CLKS_PER_SAMPLE mod (2*SLOT_WIDTH) = 0 report "CLKS_PER_BIT must be an intteger value" severity failure;
    assert CLKS_PER_SAMPLE mod MCLK_RATIO = 0 report "CLKS_PER_MCLK must be an intteger value" severity failure;
    assert 2**CLK_CNTR_WIDTH = CLKS_PER_SAMPLE report "CLK_CNTR_WIDTH truncates on calculation (is not a clean log2)" severity failure;
    assert 2**(LRCLK_BIT+1) = CLKS_PER_SAMPLE report "LRCLK_BIT truncates on calculation (is not a clean log2)" severity failure;
    assert 2**(BCLK_BIT+1) = CLKS_PER_BIT report "BCLK_BIT truncates on calculation (is not a clean log2)" severity failure;
    assert 2**(MCLK_BIT+1) = CLKS_PER_MCLK report "MCLK_BIT truncates on calculation (is not a clean log2)" severity failure;
    assert SLOT_WIDTH >= DATA_WIDTH report "SLOT_WIDTH must be >= DATA_WIDTH to fit data words" severity failure;

    -- 6 bits starting with LSB jsut above bclk
    -- -1 because the MSB comes one clock later after lrclock change
    bit_addr_lr <= clock_counter(bit_addr_lr'range) - 1;

    i2s_tx_proc: process (i_clk)
        variable bit_addr_int: integer;
    begin
        if rising_edge(i_clk) then
            if i_valid then
                lword_reg <= (i_ldata & (SLOT_WIDTH-DATA_WIDTH-1 downto 0 => '0'));
                rword_reg <= (i_rdata & (SLOT_WIDTH-DATA_WIDTH-1 downto 0 => '0'));
            end if;
            clock_counter <= clock_counter + 1;

            if and clock_counter then
                lword_out <= lword_reg;
                rword_out <= rword_reg;
            end if;

            o_mclk <= clock_counter(MCLK_BIT);
            o_bclk <= clock_counter(BCLK_BIT);
            o_lrclk <= clock_counter(LRCLK_BIT);
            o_sample_req <= and clock_counter;

            -- changes o_sdata only when bit_addr changes
            bit_addr_int := to_integer(bit_addr_lr(bit_addr_lr'high-1 downto bit_addr_lr'low));
            if bit_addr_lr(bit_addr_lr'high) = '0' then
                o_sdata <= lword_out(bit_addr_int);
            else
                o_sdata <= rword_out(bit_addr_int);
            end if;


            if i_rst then
                clock_counter <= (others => '0');
                o_sdata <= '0';
                o_sample_req <= '0';
                lword_out <= (others => '0');
                rword_out <= (others => '0');
                lword_reg <= (others => '0');
                rword_reg <= (others => '0');
            end if;
        end if;
    end process;
end architecture;
