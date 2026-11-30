-- Range: |x| <= 2^(DATA_WIDTH-1)-1 (symmetric, 14 bits: +/-8191), never the minimum code.
--        The peak may fall 1 LSB short of it (see get_sin_sample).
-- Phase 0: output 0, rising.

library ieee;
context ieee.ieee_std_context;
use ieee.math_real.all;


entity sin is
    -- Produces signed integer sin stored in BRAM. Only 1/4 period is stored.
    -- The other values are derived from symmetry.
    -- PHASE_ACC_WIDTH must be bigger than LUT_INDEX_WIDTH in order for interpolation to work.
    generic (
        -- Defaults designed for ramb36e1 to fit the wavetable in a single block.
        PHASE_ACC_WIDTH: positive := 18; -- Width of the input phase accumulator.
        LUT_INDEX_WIDTH: positive := 13; -- Width of the indices of a precalculated array with sin values
        DATA_WIDTH: positive := 14 -- Width of amplitude of the wave
    );
    port (
        i_clk:  in std_logic;
        i_rst: in std_logic;
        i_sample_tick: in std_logic;
        i_phase: in std_logic_vector(PHASE_ACC_WIDTH-1 downto 0);
        o_data: out std_logic_vector(DATA_WIDTH-1 downto 0)
    );
end sin;



architecture rtl of sin is
    -- Due to symmetry we store only 1/4 of the full wave
    constant LUT_ADDR_WIDTH: natural := LUT_INDEX_WIDTH - 2;
    constant FRAC_WIDTH: natural := PHASE_ACC_WIDTH - LUT_INDEX_WIDTH;
    constant NSAMPLES: natural := 2**LUT_ADDR_WIDTH;
    -- Worst error estimation
    constant MAX_AMPL: real := 2.0**(DATA_WIDTH - 1) - 1.0;
    constant WORST_INTERP_ERROR: real := MAX_AMPL * (MATH_PI / 2.0**LUT_INDEX_WIDTH)**2 / 2.0;
    

    -- Array containing a quarter of a sin wave
    type sin_lut_t is array (0 to NSAMPLES-1) of signed(DATA_WIDTH-1 downto 0);

    -- Function that exists only to generate a sin wave to be placed in a bram
    function generate_sin_lut(
        data_width: natural
    ) return sin_lut_t is
        variable sin_lut : sin_lut_t;
        constant amplitude : real := 2.0**(data_width - 1) - 1.0;
    begin
        for i in 0 to NSAMPLES-1 loop
            sin_lut(i) := to_signed(integer(amplitude * (ieee.math_real.sin(MATH_PI * real(i+1) / real(NSAMPLES) / 2.0))), data_width);
        end loop;
        return sin_lut;
    end function;
    
    constant CONST_SIN_TABLE: sin_lut_t := generate_sin_lut(DATA_WIDTH);

    -- Make sure the wave will be stored in bram.
    attribute ram_style: string;
    attribute ram_style of CONST_SIN_TABLE: constant is "block";

    function get_sin_sample(
        phase: std_logic_vector(LUT_INDEX_WIDTH-1 downto 0)
    ) return signed is
        variable quadrant: std_logic_vector(1 downto 0);
        variable addr: unsigned(LUT_ADDR_WIDTH - 1 downto 0);
        variable sin_val: signed(DATA_WIDTH-1 downto 0);
    begin

        quadrant := phase(phase'high downto phase'high-1);
        addr := unsigned(phase(phase'high-2 downto 0));

        -- This method of wave generation repeats 0 in some cases and misses the maximum amplitude of the
        -- target sin wave. To make it better we'd need one extra sample in the LUT but then it won't fit
        -- into a single BRAM block. Current design "hardcodes" 0 value, so it is stored at the expense
        -- of extra logic and not BRAM.
        case quadrant is
            when "00" => 
                if addr = 0 then
                    sin_val := (others => '0');
                else
                    sin_val := CONST_SIN_TABLE(to_integer(addr-1));
                end if;
            when "01" => sin_val :=  CONST_SIN_TABLE(integer(NSAMPLES - 1) - to_integer(addr));
            when "10" => 
                if addr = 0 then
                    sin_val := (others => '0');
                else
                    sin_val := -CONST_SIN_TABLE(to_integer(addr-1));
                end if;
            when others => sin_val :=  - CONST_SIN_TABLE(integer(NSAMPLES - 1) - to_integer(addr));
        end case;
        
        return sin_val;
    end function;

    -- SIMULATION DEBUG SIGNALS
    -- pragma translate_off
    signal debug_interp_of: std_logic;
    signal debug_phase_index, debug_phase_index_next: std_logic_vector(LUT_INDEX_WIDTH-1 downto 0);
    signal debug_phase_frac: signed(FRAC_WIDTH downto 0);
    signal debug_y0, debug_y1, debug_ydiff, debug_scaled_ydiff_int: signed(DATA_WIDTH-1 downto 0);
    signal debug_scaled_ydiff: signed(debug_y0'length + debug_phase_frac'length - 1 downto 0);
    signal debug_interp: signed(DATA_WIDTH downto 0);
    -- pragma translate_on
    
begin
    assert PHASE_ACC_WIDTH >= LUT_INDEX_WIDTH report "PHASE_ACC_WIDTH must be >= LUT_INDEX_WIDTH" severity failure;
    assert WORST_INTERP_ERROR < 1.0 report 
            "Worst estimated interpolation error is " & real'image(WORST_INTERP_ERROR) & 
            " >= 1 LSB and may dominate rounding error. Increase LUT_INDEX_WIDTH." 
            severity failure;
    
    interpolate_proc: process (i_clk)
        variable phase_index, phase_index_next: std_logic_vector(LUT_INDEX_WIDTH-1 downto 0);
        -- Intentionally added one bit in front for sign - easier multiplication
        -- In real math, this would represent a fixed-point number in [0, 1) (no integer part)
        variable phase_frac: signed(FRAC_WIDTH downto 0);
        variable y0, y1, ydiff, scaled_ydiff_int: signed(DATA_WIDTH-1 downto 0);
        variable scaled_ydiff: signed(y0'length + phase_frac'length - 1 downto 0);
        -- One extra bit would be needed to formally handle sum bit growth,
        -- but the interpolated value should never be wider that DATA_WIDTH 
        variable interp: signed(DATA_WIDTH downto 0);
    begin
        if rising_edge(i_clk) then
            if i_rst = '1' then 
                o_data <= (others => '0');
                debug_interp_of <= '0';

            elsif i_sample_tick = '1' then
                phase_index := i_phase(i_phase'high downto i_phase'high-LUT_INDEX_WIDTH+1);
                debug_phase_index <= phase_index;

                phase_index_next := std_logic_vector(resize(unsigned(phase_index) + 1, phase_index'length));
                debug_phase_index_next <= phase_index_next;

                -- Keeping the MSB for sign and filling it with 0
                phase_frac := (others => '0');
                phase_frac(phase_frac'high-1 downto 0) := signed(i_phase(FRAC_WIDTH-1 downto 0));
                debug_phase_frac <= phase_frac;
                
                y0 := get_sin_sample(phase_index);
                debug_y0 <= y0;

                y1 := get_sin_sample(phase_index_next);
                debug_y1 <= y1;

                -- Difference in amplitude
                ydiff := y1 - y0;
                debug_ydiff <= ydiff;

                -- (y1 - y0) * (x - x0) / (x1 - x0)
                -- (x - x0) = phase_frac
                -- (x1 - x0) = phase_index_next - phase_index = 1
                -- Right FRAC_WIDTH bits is fractional part and should be discarded
                scaled_ydiff := ydiff * phase_frac;
                debug_scaled_ydiff <= scaled_ydiff;

                -- TODO: add dither from an LFSR to scaled_ydiff before truncating. Slicing off FRAC_WIDTH bits
                --       quantizes ydiff * frac with an error that repeats every table interval (ydiff is a small
                --       integer, frac cycles through 2^FRAC_WIDTH values), which shows up as a comb of spurs at
                --       multiples of 2^LUT_INDEX_WIDTH bins in a full-period FFT (SFDR ~98 dBc for 18/13/14).
                --       Round-to-nearest alone only gains ~2 dB; dither decorrelates the error into the noise floor.
                -- Reducing MSB index by one to account for dummy sign bit from phase_frac
                scaled_ydiff_int := scaled_ydiff(scaled_ydiff'high-1 downto FRAC_WIDTH);
                debug_scaled_ydiff_int <= scaled_ydiff_int;
                
                interp := resize(y0, interp'length) + resize(scaled_ydiff_int, interp'length);
                debug_interp <= interp;


                o_data <= std_logic_vector(interp(DATA_WIDTH-1 downto 0));

                debug_interp_of <= interp(interp'high) xor interp(interp'high-1);
            end if;
        end if;
    end process;

end architecture;   
