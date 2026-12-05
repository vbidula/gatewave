-- Naive (aliasing) sawtooth: top DATA_WIDTH phase bits reinterpreted as signed.
-- Range: -2^(DATA_WIDTH-1) .. 2^(DATA_WIDTH-1)-1 (full two's complement, asymmetric;
--        14 bits: -8192 .. 8191). Mean is -0.5 LSB.
-- Phase 0: output 0, rising; wraps from max to min at half period.
-- Note: the minimum code has no positive counterpart, so negating it overflows.
-- Latency: SAW_LATENCY clocks (see synth_pkg).

library ieee;
context ieee.ieee_std_context;

entity saw is
    generic (
        PHASE_ACC_WIDTH: positive := 18; -- Width of the input phase accumulator.
        DATA_WIDTH: positive := 14
    );
    port (
        i_clk:  in std_logic;
        i_rst: in std_logic;
        i_valid: in std_logic;
        i_phase: in std_logic_vector(PHASE_ACC_WIDTH-1 downto 0);
        o_data: out std_logic_vector(DATA_WIDTH-1 downto 0);
        o_valid: out std_logic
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
                o_valid <= '0';
            elsif i_valid = '1' then
                o_data <= i_phase(PHASE_ACC_WIDTH-1 downto PHASE_ACC_WIDTH-DATA_WIDTH);
                o_valid <= '1';
            else
                o_valid <= '0';
            end if;
        end if;
    end process;

end architecture;
