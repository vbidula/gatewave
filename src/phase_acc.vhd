library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity phase_acc is
    -- The phase accumulator receives the increment word and advances the phase accumulator
    -- on each i_sample_tick to line up with the sampling freq.
    -- The increment is calculated on ARM as round(freq * 2^ACC_WIDTH / freq_s)
    generic (
        ACC_WIDTH: positive := 32; -- internal accumulator / tuning word
        PHASE_ACC_WIDTH: positive := 18 -- Width of the output phase accumulator.
        );
    port (
        i_clk:  in std_logic;
        i_rst: in std_logic;
        i_sample_tick: in std_logic;
        i_inc: in std_logic_vector(ACC_WIDTH-1 downto 0);
        o_phase_acc: out std_logic_vector(PHASE_ACC_WIDTH-1 downto 0)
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

    o_phase_acc <= std_logic_vector(acc_reg(ACC_WIDTH-1 downto ACC_WIDTH-PHASE_ACC_WIDTH));

    phase_acc_proc: process (i_clk)
    begin
        if rising_edge(i_clk) then                
            if i_rst = '1' then 
                acc_reg <= (others => '0');
            elsif i_sample_tick = '1' then
                -- no need to handle overflow, the phase is supposed to wrap
                acc_reg <= acc_reg + unsigned(i_inc);

            end if;
        end if;
    end process;
    

end architecture;