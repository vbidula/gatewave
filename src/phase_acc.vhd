library ieee;
context ieee.ieee_std_context;


entity phase_acc is
    -- The phase accumulator receives the increment word and advances the phase accumulator
    -- on each i_valid to line up with the sampling freq.
    -- The increment is calculated on ARM as round(freq * 2^ACC_WIDTH / freq_s)
    generic (
        ACC_WIDTH: positive := 32; -- internal accumulator / tuning word
        PHASE_ACC_WIDTH: positive := 18 -- Width of the output phase accumulator.
        );
    port (
        i_clk:  in std_logic;
        i_rst: in std_logic;
        i_valid: in std_logic;
        i_inc: in std_logic_vector(ACC_WIDTH-1 downto 0);
        o_phase: out std_logic_vector(PHASE_ACC_WIDTH-1 downto 0);
        o_valid: out std_logic
    );
end phase_acc;



architecture rtl of phase_acc is

    signal acc_reg: unsigned(ACC_WIDTH-1 downto 0) := (others => '0');

begin
    assert PHASE_ACC_WIDTH <= ACC_WIDTH 
        report "PHASE_ACC_WIDTH " & positive'image(PHASE_ACC_WIDTH) 
        & " cannot be higher than ACC_WIDTH " & positive'image(ACC_WIDTH) 
        & ". PHASE_ACC_WIDTH is a slice of ACC_WIDTH."
        severity failure;

    o_phase <= std_logic_vector(acc_reg(ACC_WIDTH-1 downto ACC_WIDTH-PHASE_ACC_WIDTH));

    phase_acc_proc: process (i_clk)
    begin
        if rising_edge(i_clk) then
            o_valid <= i_valid;
            if i_valid = '1' then
                -- no need to handle overflow, the phase is supposed to wrap
                acc_reg <= acc_reg + unsigned(i_inc);
            end if;
            if i_rst = '1' then 
                acc_reg <= (others => '0');
                o_valid <= '0';
            end if;
        end if;
    end process;
    

end architecture;