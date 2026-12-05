-- Naive triangle: phase shifted by +1/4 period, folded, then made bipolar.
-- Range: -2^(DATA_WIDTH-1) .. 2^(DATA_WIDTH-1)-1 (full two's complement, asymmetric;
--        14 bits: -8192 .. 8191). Mean is -0.5 LSB.
-- Phase 0: output 0, rising; peak at 1/4 period, minimum at 3/4 period.
-- Note: the minimum code has no positive counterpart, so negating it overflows.
-- Latency: TRI_LATENCY clocks (see synth_pkg).

library ieee;
context ieee.ieee_std_context;

entity tri is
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
end tri;



architecture rtl of tri is
begin
    assert DATA_WIDTH + 1 <= PHASE_ACC_WIDTH 
        report "DATA_WIDTH + 1" & positive'image(DATA_WIDTH + 1) 
        & " cannot be higher than PHASE_ACC_WIDTH " & positive'image(PHASE_ACC_WIDTH) 
        & ". DATA_WIDTH + 1 is a slice of PHASE_ACC_WIDTH (+1 to keep accuracy while folding)."
        severity failure;
    
    generate_tri_proc: process (i_clk)
    variable sp: std_logic_vector(DATA_WIDTH downto 0); -- shifted phase by 1/4 of period 
    variable fp: std_logic_vector(DATA_WIDTH-1 downto 0); -- folded phase

    begin
        if rising_edge(i_clk) then
            if i_rst = '1' then
                o_data <= (others => '0');
                o_valid <= '0';
            elsif i_valid = '1' then
                -- Modifying top bits to shift the phase by a quarter of period
                -- so it starts at 0. Equivalent to adding a quarter-period phase constant
                sp := (
                    (i_phase(i_phase'high) xor i_phase(i_phase'high - 1)) &
                    (not i_phase(i_phase'high-1)) &
                    i_phase(i_phase'high-2 downto i_phase'high-sp'high)
                );
                -- Folding the phase - top bit xor the rest of bits
                fp := (fp'range => sp(sp'high)) xor sp(fp'range);
                -- Making it bi-polar - inverting top bit and keeping the rest
                o_data <= (not fp(fp'high) & fp(fp'high-1 downto 0));
                o_valid <= '1';
            else
                o_valid <= '0';
            end if;
        end if;
    end process;

end architecture;
