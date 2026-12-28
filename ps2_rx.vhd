library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity ps2_rx is
    Port (
        clk_100MHz : in  STD_LOGIC;
        reset      : in  STD_LOGIC;
        ps2_clk    : in  STD_LOGIC;
        ps2_data   : in  STD_LOGIC;
        rx_done    : out STD_LOGIC;
        scan_code  : out STD_LOGIC_VECTOR(7 downto 0)
    );
end ps2_rx;

architecture Behavioral of ps2_rx is
    -- Dong bo 2 tang cho tin hieu bat dong bo
    signal ps2c_sync   : std_logic_vector(1 downto 0) := (others => '1');
    signal ps2d_sync   : std_logic_vector(1 downto 0) := (others => '1');

    -- Xung lay mau 2MHz (0.5us) -> loc 4 mau (~2us)
    signal sample_cnt  : integer range 0 to 49 := 0;
    signal sample_tick : std_logic := '0';

    signal filter_reg  : std_logic_vector(3 downto 0) := (others => '1');
    signal f_ps2c_reg  : std_logic := '1';
    signal f_ps2c_next : std_logic;
    signal fall_edge   : std_logic;

    signal bit_cnt     : integer range 0 to 10 := 0;
    signal shift_reg   : std_logic_vector(10 downto 0) := (others => '1');
    signal timeout_cnt : integer range 0 to 4000 := 0; -- 2ms (4000 * 0.5us)

    function odd_parity_ok(d : std_logic_vector(7 downto 0); p : std_logic) return boolean is
        variable x : std_logic := p;
    begin
        for i in 0 to 7 loop
            x := x xor d(i);
        end loop;
        return (x = '1');
    end function;
begin
    -- 1. Dong bo ps2_clk, ps2_data theo clk_100MHz
    process(clk_100MHz, reset)
    begin
        if reset = '1' then
            ps2c_sync <= (others => '1');
            ps2d_sync <= (others => '1');
        elsif rising_edge(clk_100MHz) then
            ps2c_sync <= ps2c_sync(0) & ps2_clk;
            ps2d_sync <= ps2d_sync(0) & ps2_data;
        end if;
    end process;

    -- 2. Tao xung lay mau moi 0.5us
    process(clk_100MHz, reset)
    begin
        if reset = '1' then
            sample_cnt  <= 0;
            sample_tick <= '0';
        elsif rising_edge(clk_100MHz) then
            if sample_cnt = 49 then
                sample_cnt  <= 0;
                sample_tick <= '1';
            else
                sample_cnt  <= sample_cnt + 1;
                sample_tick <= '0';
            end if;
        end if;
    end process;

    -- 3. Loc nhieu va phat hien suon xuong (reset ve '1' de khong tao canh gia)
    process(clk_100MHz, reset)
    begin
        if reset = '1' then
            filter_reg <= (others => '1');
            f_ps2c_reg <= '1';
        elsif rising_edge(clk_100MHz) then
            if sample_tick = '1' then
                filter_reg <= ps2c_sync(1) & filter_reg(3 downto 1);
                f_ps2c_reg <= f_ps2c_next;
            end if;
        end if;
    end process;

    f_ps2c_next <= '1' when filter_reg = "1111" else
                   '0' when filter_reg = "0000" else
                   f_ps2c_reg;

    fall_edge <= '1' when (sample_tick = '1' and f_ps2c_reg = '1' and f_ps2c_next = '0') else '0';

    -- 4. Dich 11 bit, kiem tra Start/Stop/Parity va timeout tu phuc hoi
    process(clk_100MHz, reset)
        variable frame : std_logic_vector(10 downto 0);
    begin
        if reset = '1' then
            bit_cnt     <= 0;
            shift_reg   <= (others => '1');
            rx_done     <= '0';
            scan_code   <= (others => '0');
            timeout_cnt <= 0;
        elsif rising_edge(clk_100MHz) then
            rx_done <= '0';

            if fall_edge = '1' then
                timeout_cnt <= 0;
                frame := ps2d_sync(1) & shift_reg(10 downto 1);
                shift_reg <= frame;

                if bit_cnt = 10 then
                    bit_cnt <= 0;
                    if (frame(0) = '0') and (frame(10) = '1') and
                       odd_parity_ok(frame(8 downto 1), frame(9)) then
                        scan_code <= frame(8 downto 1);
                        rx_done   <= '1';
                    end if;
                else
                    bit_cnt <= bit_cnt + 1;
                end if;
            elsif sample_tick = '1' and bit_cnt /= 0 then
                if timeout_cnt = 4000 then
                    bit_cnt     <= 0;
                    timeout_cnt <= 0;
                else
                    timeout_cnt <= timeout_cnt + 1;
                end if;
            end if;
        end if;
    end process;
end Behavioral;
