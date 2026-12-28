library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity ps2_hw_test is
    Port (
        clk_100MHz : in  STD_LOGIC;
        reset_btn  : in  STD_LOGIC; -- BTN0 (D9)
        -- Giao tiep ban phim PS/2 (Pmod JA)
        ps2_clk    : in  STD_LOGIC; -- JA1 (G13)
        ps2_data   : in  STD_LOGIC; -- JA2 (B11)
        -- 4 LED don tren Arty A7-35T: LD4(H5), LD5(J5), LD6(T9), LD7(T10)
        led        : out STD_LOGIC_VECTOR(3 downto 0);
        -- Khai bao de dung thang arty_a7.xdc hien co (khong can sua XDC)
        hsync      : out STD_LOGIC;
        vsync      : out STD_LOGIC;
        vga_r      : out STD_LOGIC_VECTOR(3 downto 0);
        vga_g      : out STD_LOGIC_VECTOR(3 downto 0);
        vga_b      : out STD_LOGIC_VECTOR(3 downto 0)
    );
end ps2_hw_test;

architecture Behavioral of ps2_hw_test is
    signal ps2c_sync     : std_logic_vector(1 downto 0) := (others => '1');
    signal ps2d_sync     : std_logic_vector(1 downto 0) := (others => '1');
    signal ps2c_prev     : std_logic := '1';

    signal rx_done       : std_logic;
    signal scan_code     : std_logic_vector(7 downto 0);

    -- Giu sang LED 0.3 giay (30,000,000 chu ky 100MHz) de mat thuong nhin thay
    constant HOLD_CYCLES : integer := 30000000;
    signal clk_edge_cnt  : integer range 0 to HOLD_CYCLES := 0;
    signal rx_ok_cnt     : integer range 0 to HOLD_CYCLES := 0;
begin
    -- Tat tam tin hieu VGA khi test ban phim
    hsync <= '1';
    vsync <= '1';
    vga_r <= (others => '0');
    vga_g <= (others => '0');
    vga_b <= (others => '0');

    -- Goi truc tiep khoi ps2_rx hien co trong project
    U_PS2: entity work.ps2_rx
        port map (
            clk_100MHz => clk_100MHz,
            reset      => reset_btn,
            ps2_clk    => ps2_clk,
            ps2_data   => ps2_data,
            rx_done    => rx_done,
            scan_code  => scan_code
        );

    process(clk_100MHz, reset_btn)
    begin
        if reset_btn = '1' then
            ps2c_sync    <= (others => '1');
            ps2d_sync    <= (others => '1');
            ps2c_prev    <= '1';
            clk_edge_cnt <= 0;
            rx_ok_cnt    <= 0;
        elsif rising_edge(clk_100MHz) then
            ps2c_sync <= ps2c_sync(0) & ps2_clk;
            ps2d_sync <= ps2d_sync(0) & ps2_data;
            ps2c_prev <= ps2c_sync(1);

            -- 1. Bat moi suon xuong tho tren ps2_clk (khong loc / khong kiem tra Parity)
            if ps2c_prev = '1' and ps2c_sync(1) = '0' then
                clk_edge_cnt <= HOLD_CYCLES;
            elsif clk_edge_cnt > 0 then
                clk_edge_cnt <= clk_edge_cnt - 1;
            end if;

            -- 2. Bat xung rx_done hop le tu khoi ps2_rx (dung Start, Stop, Parity)
            if rx_done = '1' then
                rx_ok_cnt <= HOLD_CYCLES;
            elsif rx_ok_cnt > 0 then
                rx_ok_cnt <= rx_ok_cnt - 1;
            end if;
        end if;
    end process;

    led(0) <= ps2c_sync(1);                        -- LD4 (H5):  Muc logic PS2_CLK
    led(1) <= ps2d_sync(1);                        -- LD5 (J5):  Muc logic PS2_DATA
    led(2) <= '1' when clk_edge_cnt > 0 else '0';  -- LD6 (T9):  Co xung CLK vao chan G13
    led(3) <= '1' when rx_ok_cnt > 0 else '0';     -- LD7 (T10): ps2_rx giai ma frame dung
end Behavioral;
