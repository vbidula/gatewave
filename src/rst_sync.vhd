-- Holds rst on the core and releases in sync with clk when MMCM is locked

library ieee;
context ieee.ieee_std_context;

entity rst_sync is
    generic (
        STAGES: positive := 3
    );
    port (
        i_clk:  in std_logic;
        i_arst: in std_logic;
        o_rst: out std_logic
    );
end rst_sync;



architecture rtl of rst_sync is
    signal sync_reg: std_logic_vector(STAGES-1 downto 0) := (others => '1');
    attribute ASYNC_REG: string;
    attribute ASYNC_REG of sync_reg: signal is "TRUE";
begin
    assert STAGES >= 2  report "STAGES must be larger than 2 to ensure rst syncronization" severity failure;
    o_rst <= sync_reg(sync_reg'high);

    rst_sync_proc: process (i_clk, i_arst)
    begin
        if i_arst then
            sync_reg <= (others => '1');
        elsif rising_edge(i_clk) then
            sync_reg <= sync_reg(sync_reg'high - 1 downto 0) & '0';
        end if;
    end process;
end architecture;
