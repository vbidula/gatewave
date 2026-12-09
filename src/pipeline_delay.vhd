library ieee;
context ieee.ieee_std_context;

entity pipeline_delay is
    generic(
        DATA_WIDTH: positive;
        DELAY_CLK: natural
    );
    port(
        i_clk: in std_logic;
        i_rst: in std_logic;
        i_data: in std_logic_vector(DATA_WIDTH-1 downto 0);
        i_valid: in std_logic;
        o_data: out std_logic_vector(DATA_WIDTH-1 downto 0);
        o_valid: out std_logic
    );
end pipeline_delay;


architecture rtl of pipeline_delay is
    type vector_array_t is array (natural range <>) of std_logic_vector;
begin
    no_delay: if DELAY_CLK = 0 generate
        o_data <= i_data;
        o_valid <= i_valid;
    end generate;

    pos_delay: if DELAY_CLK > 0 generate
        signal data_line: vector_array_t(0 to DELAY_CLK-1)(DATA_WIDTH-1 downto 0);
        signal valid_line: std_logic_vector(0 to DELAY_CLK-1);
    begin
        o_data <= data_line(data_line'high);
        o_valid <= valid_line(valid_line'high);

        pipeline_delay_proc: process (i_clk)
        begin
            if rising_edge(i_clk) then
                data_line(0) <= i_data;
                valid_line(0) <= i_valid;
                for i in 1 to data_line'high loop
                    data_line(i) <= data_line(i-1);
                    valid_line(i) <= valid_line(i-1);
                end loop;

                if i_rst = '1' then
                    valid_line <= (others => '0');
                end if;
            end if;
        end process;
    end generate;
end architecture;