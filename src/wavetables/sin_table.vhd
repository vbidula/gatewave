library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use ieee.math_real.all;


entity sin_table is
    -- Produces signed integer sine stored in BRAM. Only 1/4 period is stored.
    -- The other values are derived from symmentry.
    generic (
        -- Defaults designed for ramb36e1 to fit the wavetable in a single block.
        PHASE_CNT_WIDTH: natural := 18; -- Width of a counter on the input.
        LUT_INDEX_WIDTH: natural := 13; -- Witdh of the indices of a precalculated array with sine values
        DATA_WIDTH: natural := 14 -- Amplitude of the wave
    );
    port (
        i_clk:  in std_logic;
        i_rst: in std_logic;
        i_phase_cnt: in std_logic_vector(PHASE_CNT_WIDTH-1 downto 0);
        o_data: out std_logic_vector(DATA_WIDTH-1 downto 0)
    );
end sin_table;



architecture rtl of sin_table is
    constant LUT_ADDR_WIDTH: natural := LUT_INDEX_WIDTH - 2; -- Due to symmetry we store only 1/4 of the full wave
    constant FRAC_WIDTH: natural := PHASE_CNT_WIDTH - LUT_ADDR_WIDTH;
    constant NSAMPLES: natural := 2**LUT_ADDR_WIDTH;
    
    -- Array containing a quarter of a sine wave
    type signed_array is array (0 to NSAMPLES-1) of signed(DATA_WIDTH-1 downto 0);

    -- Function that exists only to generate a sine wave to be placed in a bram
    function generate_sine_lut(
        samplebw: natural
    ) return signed_array is
        variable sine_table : signed_array;
        constant amplitude : real := 2.0**(samplebw - 1) - 1.0;
    begin
        for i in 0 to NSAMPLES-1 loop
            sine_table(i) := to_signed(integer(amplitude * (sin(math_pi * real(i) / real(NSAMPLES) / 2.0))), samplebw);
        end loop;
        return sine_table;
    end function;
    
    constant CONST_SIN_TABLE: signed_array := generate_sine_lut(DATA_WIDTH);

    -- Make sure the wave will be stored in bram.
    attribute ram_style: string;
    attribute ram_style of CONST_SIN_TABLE: constant is "block";

    function get_sine_sample(
        phase: std_logic_vector(LUT_ADDR_WIDTH-1 downto 0);
        lut: signed_array
    ) return signed is
        variable quadrant: std_logic_vector(1 downto 0);
        variable addr: unsigned(LUT_ADDR_WIDTH - 1 downto 0);
        variable sine_val: signed(DATA_WIDTH-1 downto 0);
    begin
        quadrant := phase(phase'high downto phase'high-1);
        addr := unsigned(phase(phase'high-2 downto 0));

        case quadrant is
            when "00" => sine_val := CONST_SIN_TABLE(to_integer(addr));
            when "01" => sine_val :=  CONST_SIN_TABLE(integer(NSAMPLES - 1) - to_integer(addr));
            when "10" => sine_val :=  - CONST_SIN_TABLE(to_integer(addr));
            when others => sine_val :=  - CONST_SIN_TABLE(integer(NSAMPLES - 1) - to_integer(addr));
        end case;
        
        return sine_val;
    end function;

    -- SIMULATION DEBUG SIGNALS
    -- pragma translate_off
    signal debug_interp_overflow: std_logic;
    -- pragma translate_on
    
begin
    interpolate: process (i_clk)
        variable phase_index, phase_index_next: std_logic_vector(LUT_ADDR_WIDTH-1 downto 0);
        -- Intentionally added one bit in front for sign - easier multiplication
        -- In real math, this would represent a fixed-point number in [0, 1) (no integer part)
        variable phase_frac: signed(FRAC_WIDTH downto 0);
        variable y0, y1, ydiff: signed(DATA_WIDTH-1 downto 0);
        
        variable scaled_ydiff: signed(DATA_WIDTH+FRAC_WIDTH-1 downto 0);
        -- One extra bit would be needed to formally handle sum bit growth,
        -- but the interpolated value should never be wider that DATA_WIDTH
        variable interp: signed(DATA_WIDTH downto 0);
    begin
        if i_rst = '1' then 
            o_data <= (others => '0');

        else
            phase_index := i_phase_cnt(i_phase_cnt'high downto i_phase_cnt'high-LUT_ADDR_WIDTH);
            phase_index_next := std_logic_vector(unsigned(phase_index) + 1);
            phase_frac(phase_frac'high-1 downto 0) := signed(i_phase_cnt(FRAC_WIDTH-1 downto 0));

            y0 := get_sine_sample(phase_index, CONST_SIN_TABLE);
            y1 := get_sine_sample(phase_index_next, CONST_SIN_TABLE);

            -- Difference in amplitude
            ydiff := y1 - y0;
            -- (y1 - y0) * (x - x0) / (x1 - x0)
            -- (x - x0) = phase_frac
            -- (x1 - x0) = phase_index_next - phase_index = 1
            -- Rifht FRAC_WIDTH bits is fractional part and should be discarded
            scaled_ydiff := (ydiff * phase_frac);
            interp := y0 + scaled_ydiff;


            o_data <= std_logic_vector(interp(DATA_WIDTH-1 downto 0));
             -- TODO: make sure this is never 1 in simulation
            debug_interp_overflow <= std_logic(interp(DATA_WIDTH));
        end if;
    end process;

end architecture;
