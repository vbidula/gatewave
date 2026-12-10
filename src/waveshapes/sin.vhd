-- Range: |x| <= 2^(DATA_WIDTH-1)-1 (symmetric, 18 bits: +/-131071), never the minimum code.
--        The peak may fall 1 LSB short of it (see lut_request).
-- Phase 0: output 0, rising.
-- Latency: SIN_LATENCY clocks (see synth_pkg).

library ieee;
context ieee.ieee_std_context;
use ieee.math_real.all;


entity sin is
    -- Produces signed integer sin stored in BRAM. Only 1/4 period is stored.
    -- The other values are derived from symmetry.
    -- PHASE_ACC_WIDTH must be bigger than LUT_INDEX_WIDTH in order for interpolation to work.
    generic (
        -- Defaults designed for ramb36e1 to fit the wavetable in a single block
        -- (two read ports of 2K x 18: DATA_WIDTH > 18 needs a second block).
        PHASE_ACC_WIDTH: positive := 20; -- Width of the input phase accumulator.
        LUT_INDEX_WIDTH: positive := 13; -- Width of the indices of a precalculated array with sin values
        DATA_WIDTH: positive := 18 -- Width of amplitude of the wave
    );
    port (
        i_clk:  in std_logic;
        i_rst: in std_logic;
        i_valid: in std_logic;
        i_phase: in std_logic_vector(PHASE_ACC_WIDTH-1 downto 0);
        o_data: out std_logic_vector(DATA_WIDTH-1 downto 0);
        o_valid: out std_logic
    );
end sin;



architecture rtl of sin is
    -- Due to symmetry only 1/4 of the full wave is stored
    constant LUT_ADDR_WIDTH: natural := LUT_INDEX_WIDTH - 2;
    constant FRAC_WIDTH: natural := PHASE_ACC_WIDTH - LUT_INDEX_WIDTH;
    constant NSAMPLES: natural := 2**LUT_ADDR_WIDTH;
    -- Worst error estimation
    constant MAX_AMPL: real := 2.0**(DATA_WIDTH - 1) - 1.0;
    constant WORST_INTERP_ERROR: real := MAX_AMPL * (MATH_PI / 2.0**LUT_INDEX_WIDTH)**2 / 2.0;


    -- Array containing a quarter of a sin wave
    type sin_lut_t is array (0 to NSAMPLES-1) of signed(DATA_WIDTH-1 downto 0);

    -- LUT request record returned by lut_request function. The function is separate
    -- so a register can be added before sample read enabling the use of BRAM
    type lut_req_t is record
        addr: unsigned(LUT_ADDR_WIDTH-1 downto 0);
        neg: std_logic;
        zero: std_logic;
    end record;

    -- Function that exists only to generate a sin wave to be placed in a bram
    function generate_sin_lut
    return sin_lut_t is
        variable sin_lut : sin_lut_t;
    begin
        for i in 0 to NSAMPLES-1 loop
            sin_lut(i) := to_signed(integer(MAX_AMPL * (ieee.math_real.sin(MATH_PI * real(i+1) / real(NSAMPLES) / 2.0))), DATA_WIDTH);
        end loop;
        return sin_lut;
    end function;

    constant SIN_LUT: sin_lut_t := generate_sin_lut;

    -- DATA DELAY SIGNALS - to add registers for BRAM and DSP blocks
    signal raw0_s1, raw1_s1: signed(DATA_WIDTH-1 downto 0);
    -- Make sure the wave will be stored in bram.
    attribute rom_style: string;
    attribute rom_style of raw0_s1: signal is "block";
    attribute rom_style of raw1_s1: signal is "block";

    signal req0_s1, req1_s1: lut_req_t;
    -- Intentionally added one bit in front for sign - easier multiplication
    -- In real math, this would represent a fixed-point number in [0, 1) (no integer part)
    signal phase_frac_s1: signed(FRAC_WIDTH downto 0);
    signal valid_s1, valid_s2: std_logic;
    signal y0_s2: signed(DATA_WIDTH-1 downto 0);
    signal prod_s2: signed(DATA_WIDTH + FRAC_WIDTH downto 0); -- DSP mult output

    function lut_request(
        phase: std_logic_vector(LUT_INDEX_WIDTH-1 downto 0)
    ) return lut_req_t is
        variable quadrant: std_logic_vector(1 downto 0);
        variable addr: unsigned(LUT_ADDR_WIDTH - 1 downto 0);
        variable lut_req: lut_req_t;
    begin
        quadrant := phase(phase'high downto phase'high-1);
        addr := unsigned(phase(phase'high-2 downto 0));
        lut_req.addr := (others => '0');
        lut_req.neg := '0';
        lut_req.zero := '0';

        -- This method of wave generation repeats 0 in some cases and misses the maximum amplitude of the
        -- target sin wave. To make it better we'd need one extra sample in the LUT but then it won't fit
        -- into a single BRAM block. Current design "hardcodes" 0 value, so it is stored at the expense
        -- of extra logic and not BRAM.
        case quadrant is
            when "00" =>
                if addr = 0 then
                    lut_req.zero := '1';
                else
                    lut_req.addr := addr-1;
                end if;
            when "01" =>
                lut_req.addr := not addr;
            when "10" =>
                if addr = 0 then
                    lut_req.zero := '1';
                else
                    lut_req.neg := '1';
                    lut_req.addr := addr-1;
                end if;
            when others =>
                lut_req.neg := '1';
                lut_req.addr := not addr;
        end case;
        return lut_req;
    end function;

    -- Takes already-read sample and applies negation / zero mux
    function lut_apply(
        raw: signed(DATA_WIDTH-1 downto 0);
        req: lut_req_t
    ) return signed is
    begin
        if req.zero = '1' then
            return (raw'range => '0');
        elsif req.neg = '1' then
            return -raw;
        else
            return raw;
        end if;
    end function;


begin
    assert PHASE_ACC_WIDTH >= LUT_INDEX_WIDTH report "PHASE_ACC_WIDTH must be >= LUT_INDEX_WIDTH" severity failure;
    assert WORST_INTERP_ERROR < 1.0 report
            "Worst estimated interpolation error is " & real'image(WORST_INTERP_ERROR) &
            " >= 1 LSB and may dominate rounding error. Increase LUT_INDEX_WIDTH."
            severity failure;

    interpolate_proc: process (i_clk)
        variable idx0_s0, idx1_s0: std_logic_vector(LUT_INDEX_WIDTH-1 downto 0); -- phase indices
        variable y0_s1, y1_s1, dy_s1, prod_int_s2: signed(DATA_WIDTH-1 downto 0);
        -- One extra bit would be needed to formally handle sum bit growth,
        -- but the interpolated value should never be wider that DATA_WIDTH
        variable interp_s2: signed(DATA_WIDTH downto 0);
        variable lut_req0_s0, lut_req1_s0: lut_req_t;
    begin
        if rising_edge(i_clk) then
            idx0_s0 := i_phase(i_phase'high downto i_phase'high-LUT_INDEX_WIDTH+1);
            idx1_s0 := std_logic_vector(resize(unsigned(idx0_s0) + 1, idx0_s0'length));

            -- Keeping the MSB for sign and filling it with 0
            phase_frac_s1 <= ('0' & signed(i_phase(FRAC_WIDTH-1 downto 0)));

            lut_req0_s0 := lut_request(idx0_s0);
            req0_s1 <= lut_req0_s0;
            raw0_s1 <= SIN_LUT(to_integer(lut_req0_s0.addr));
            y0_s1 := lut_apply(raw0_s1, req0_s1);

            lut_req1_s0 := lut_request(idx1_s0);
            req1_s1 <= lut_req1_s0;
            raw1_s1 <= SIN_LUT(to_integer(lut_req1_s0.addr));
            y1_s1 := lut_apply(raw1_s1, req1_s1);

            -- Difference in amplitude
            dy_s1 := y1_s1 - y0_s1;

            -- (y1 - y0) * (x - x0) / (x1 - x0)
            -- (x - x0) = phase_frac
            -- (x1 - x0) = idx1 - idx0 = 1
            -- Right FRAC_WIDTH bits is fractional part and should be discarded
            prod_s2 <= dy_s1 * phase_frac_s1;

            -- TODO: add dither from an LFSR to prod_s2 before truncating. Slicing off FRAC_WIDTH bits
            --       quantizes dy * frac with an error that repeats every table interval (dy is a small
            --       integer, frac cycles through 2^FRAC_WIDTH values), which shows up as a comb of spurs at
            --       multiples of 2^LUT_INDEX_WIDTH bins in a full-period FFT (SFDR ~98 dBc for 18/13/14).
            --       Round-to-nearest alone only gains ~2 dB; dither decorrelates the error into the noise floor.
            -- Reducing MSB index by one to account for dummy sign bit from phase_frac
            prod_int_s2 := prod_s2(prod_s2'high-1 downto FRAC_WIDTH);

            y0_s2 <= y0_s1;
            interp_s2 := resize(y0_s2, interp_s2'length) + resize(prod_int_s2, interp_s2'length);


            o_data <= std_logic_vector(interp_s2(DATA_WIDTH-1 downto 0));
            valid_s1 <= i_valid;
            valid_s2 <= valid_s1;
            o_valid <= valid_s2;

            assert i_rst = '1' or interp_s2(interp_s2'high) = interp_s2(interp_s2'high-1) report "interp overflow" severity error;

            if i_rst = '1' then
                valid_s1 <= '0';
                valid_s2 <= '0';
                o_valid <= '0';
            end if;
        end if;
    end process;

end architecture;
