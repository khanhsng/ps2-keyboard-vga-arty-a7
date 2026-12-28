library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity vga_sync is
    Port (
        clk_100MHz : in  STD_LOGIC;
        reset      : in  STD_LOGIC;
        hsync      : out STD_LOGIC;
        vsync      : out STD_LOGIC;
        video_on   : out STD_LOGIC;
        p_tick     : out STD_LOGIC; -- Xung 25MHz
        pixel_x    : out STD_LOGIC_VECTOR(9 downto 0);
        pixel_y    : out STD_LOGIC_VECTOR(9 downto 0)
    );
end vga_sync;

architecture Behavioral of vga_sync is
    -- Thông s? chu?n VGA 640x480 @ 60Hz (v?i pixel clock 25MHz)
    constant HD: integer := 640; -- Vùng hi?n th? ngang
    constant HF: integer := 16;  -- Front porch ngang
    constant HB: integer := 48;  -- Back porch ngang
    constant HR: integer := 96;  -- Xung ??ng b? HSYNC
    
    constant VD: integer := 480; -- Vùng hi?n th? d?c
    constant VF: integer := 10;  -- Front porch d?c
    constant VB: integer := 33;  -- Back porch d?c
    constant VR: integer := 2;   -- Xung ??ng b? VSYNC

    signal clk_div   : unsigned(1 downto 0) := (others => '0');
    signal pixel_clk : std_logic;
    signal h_count   : integer range 0 to 799 := 0;
    signal v_count   : integer range 0 to 524 := 0;
begin
    -- Chia xung 100MHz xu?ng 25MHz (chia 4)
    process(clk_100MHz)
    begin
        if rising_edge(clk_100MHz) then
            clk_div <= clk_div + 1;
        end if;
    end process;
    pixel_clk <= '1' when clk_div = "00" else '0';
    p_tick    <= pixel_clk;

    -- B? ??m quét ngang và quét d?c
    process(clk_100MHz, reset)
    begin
        if reset = '1' then
            h_count <= 0;
            v_count <= 0;
        elsif rising_edge(clk_100MHz) then
            if pixel_clk = '1' then
                if h_count = (HD + HF + HB + HR - 1) then
                    h_count <= 0;
                    if v_count = (VD + VF + VB + VR - 1) then
                        v_count <= 0;
                    else
                        v_count <= v_count + 1;
                    end if;
                else
                    h_count <= h_count + 1;
                end if;
            end if;
        end if;
    end process;

    -- T?o xung HSYNC và VSYNC (tích c?c m?c th?p)
    hsync <= '0' when (h_count >= (HD + HF) and h_count <= (HD + HF + HR - 1)) else '1';
    vsync <= '0' when (v_count >= (VD + VF) and v_count <= (VD + VF + VR - 1)) else '1';

    -- Tín hi?u cho phép v? hình
    video_on <= '1' when (h_count < HD and v_count < VD) else '0';
    pixel_x  <= std_logic_vector(to_unsigned(h_count, 10));
    pixel_y  <= std_logic_vector(to_unsigned(v_count, 10));
end Behavioral;