library ieee;
context ieee.ieee_std_context;

entity saw is
    generic (
        PHASE_ACC_WIDTH: positive := 18; -- Width of the input phase accumulator.
        DATA_WIDTH: positive := 14 -- Amplitude of the wave
    );
    port (
        i_clk:  in std_logic;
        i_rst: in std_logic;
        i_sample_tick: in std_logic;
        i_phase: in std_logic_vector(PHASE_ACC_WIDTH-1 downto 0);
        o_data: out std_logic_vector(DATA_WIDTH-1 downto 0)
    );
end saw;



architecture rtl of saw is
begin
    assert DATA_WIDTH <= PHASE_ACC_WIDTH 
        report "DATA_WIDTH " & positive'image(DATA_WIDTH) 
        & " cannot be higher than PHASE_ACC_WIDTH " & positive'image(PHASE_ACC_WIDTH) 
        & ". DATA_WIDTH is a slice of PHASE_ACC_WIDTH."
        severity failure;
    generate_saw_proc: process (i_clk)

    begin
        if rising_edge(i_clk) then
            if i_rst = '1' then
                o_data <= (others => '0');
            elsif i_sample_tick = '1' then
                o_data <= i_phase(PHASE_ACC_WIDTH-1 downto PHASE_ACC_WIDTH-DATA_WIDTH);
            end if;
        end if;
    end process;

end architecture;
