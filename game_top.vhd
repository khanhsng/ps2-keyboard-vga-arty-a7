library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity game_top is
    Port (
        clk_100MHz : in  STD_LOGIC;
        reset_btn  : in  STD_LOGIC; -- Nut BTN0 (D9)
        -- Giao tiep ban phim PS/2 (Pmod JA)
        ps2_clk    : in  STD_LOGIC;
        ps2_data   : in  STD_LOGIC;
        -- 4 den LED don kiem tra phim W, A, S, D (H5, J5, T9, T10)
        led        : out STD_LOGIC_VECTOR(3 downto 0);
        -- Giao tiep man hinh VGA (Pmod JB & JC)
        hsync      : out STD_LOGIC;
        vsync      : out STD_LOGIC;
        vga_r      : out STD_LOGIC_VECTOR(3 downto 0);
        vga_g      : out STD_LOGIC_VECTOR(3 downto 0);
        vga_b      : out STD_LOGIC_VECTOR(3 downto 0)
    );
end game_top;

 architecture Behavioral of game_top is
    -- Tin hieu ket noi noi bo
    signal video_on   : std_logic;
    signal vsync_sig  : std_logic;
    signal vsync_prev : std_logic := '1';
    signal frame_tick : std_logic;
    signal pix_x_vec  : std_logic_vector(9 downto 0);
    signal pix_y_vec  : std_logic_vector(9 downto 0);
    signal pix_x      : integer range 0 to 799;
    signal pix_y      : integer range 0 to 524;

    signal rx_done    : std_logic;
    signal scan_code  : std_logic_vector(7 downto 0);
    signal key_w, key_a, key_s, key_d, key_space : std_logic;

    -- Thong so nhan vat (hinh chu nhat)
    constant GROUND_Y : integer := 400; -- Cao do mat dat
    constant CHAR_W   : integer := 24;  -- Chieu rong nhan vat
    signal char_h     : integer range 15 to 40 := 40; -- 40 dung, 20 cui
    signal char_x     : integer range 0 to 640 := 100;
    signal char_y     : integer range 0 to 480 := 360; -- Toa do dinh dau nhan vat
    signal vel_y      : integer range -20 to 20 := 0;  -- Van toc nhay/roi
    signal on_ground  : std_logic := '1';

    -- Chuong ngai vat di chuyen tu phai sang trai
    constant OBS_W    : integer := 20;
    constant OBS_H    : integer := 30;
    constant OBS_Y    : integer := GROUND_Y - OBS_H; -- 370
    signal obs_x      : integer range -50 to 700 := 620;
begin
    -- 1. Khoi dong bo VGA
    U_VGA: entity work.vga_sync
        port map (
            clk_100MHz => clk_100MHz,
            reset      => reset_btn,
            hsync      => hsync,
            vsync      => vsync_sig,
            video_on   => video_on,
            p_tick     => open,
            pixel_x    => pix_x_vec,
            pixel_y    => pix_y_vec
        );
    vsync <= vsync_sig;
    pix_x <= to_integer(unsigned(pix_x_vec));
    pix_y <= to_integer(unsigned(pix_y_vec));

    -- 2. Khoi thu du lieu PS/2
    U_PS2: entity work.ps2_rx
        port map (
            clk_100MHz => clk_100MHz,
            reset      => reset_btn,
            ps2_clk    => ps2_clk,
            ps2_data   => ps2_data,
            rx_done    => rx_done,
            scan_code  => scan_code
        );

    -- 3. Khoi giai ma phim W, A, S, D va Space
    U_KEY: entity work.key_decoder
        port map (
            clk_100MHz => clk_100MHz,
            reset      => reset_btn,
            rx_done    => rx_done,
            scan_code  => scan_code,
            key_w      => key_w,
            key_a      => key_a,
            key_s      => key_s,
            key_d      => key_d,
            key_space  => key_space
        );

    -- Hien thi trang thai phim len 4 LED don tren Arty A7-35T:
    -- led(3)/LD7(T10)=W, led(2)/LD6(T9)=A, led(1)/LD5(J5)=S, led(0)/LD4(H5)=D
    led <= key_w & key_a & key_s & key_d;

    -- Tao xung nhip cap nhat game 60Hz (bat suon xuong cua vsync)
    process(clk_100MHz, reset_btn)
    begin
        if reset_btn = '1' then
            vsync_prev <= '1';
        elsif rising_edge(clk_100MHz) then
            vsync_prev <= vsync_sig;
        end if;
    end process;
    frame_tick <= '1' when (vsync_prev = '1' and vsync_sig = '0') else '0';

    -- 4. Logic vat ly va di chuyen nhan vat (game_logic)
    process(clk_100MHz, reset_btn)
        variable next_h : integer range 15 to 40;
        variable next_y : integer range 0 to 480;
    begin
        if reset_btn = '1' then
            char_x    <= 100;
            char_y    <= GROUND_Y - 40;
            char_h    <= 40;
            vel_y     <= 0;
            on_ground <= '1';
            obs_x     <= 620;
        elsif rising_edge(clk_100MHz) then
            if frame_tick = '1' then
                -- Cap nhat chieu cao (nhay tu tu the cui se tu dung day)
                if on_ground = '1' and key_s = '1' and key_space = '0' and key_w = '0' then
                    next_h := 20;
                else
                    next_h := 40;
                end if;
                char_h <= next_h;

                -- Di chuyen trai / phai (giu ca A va D se dung yen)
                if key_a = '1' and key_d = '0' and char_x > 10 then
                    char_x <= char_x - 4;
                elsif key_d = '1' and key_a = '0' and char_x < (630 - CHAR_W) then
                    char_x <= char_x + 4;
                end if;

                -- Nhay va trong luc (dong bo theo next_h, khong bi huy nhay hoac lun dat)
                if on_ground = '1' then
                    next_y := GROUND_Y - next_h;
                    char_y <= next_y;
                    if key_space = '1' then
                        vel_y     <= -12; -- Nhay thuong
                        on_ground <= '0';
                    elsif key_w = '1' then
                        vel_y     <= -16; -- Nhay cao
                        on_ground <= '0';
                    end if;
                else
                    if (char_y + vel_y) >= (GROUND_Y - next_h) then
                        char_y    <= GROUND_Y - next_h;
                        vel_y     <= 0;
                        on_ground <= '1';
                    else
                        char_y <= char_y + vel_y;
                        vel_y  <= vel_y + 1; -- Gia toc trong truong
                    end if;
                end if;

                -- Chuong ngai vat truot het qua mep trai moi quay lai ben phai
                if obs_x <= -OBS_W then
                    obs_x <= 640;
                else
                    obs_x <= obs_x - 4;
                end if;
            end if;
        end if;
    end process;

    -- 5. Khoi ve do hoa ra man hinh VGA (pixel_gen)
    process(video_on, pix_x, pix_y, char_x, char_y, char_h, obs_x)
    begin
        if video_on = '0' then
            vga_r <= "0000";
            vga_g <= "0000";
            vga_b <= "0000";
        else
            -- Ve nhan vat (Mau vang)
            if (pix_x >= char_x and pix_x < char_x + CHAR_W) and
               (pix_y >= char_y and pix_y < char_y + char_h) then
                vga_r <= "1111";
                vga_g <= "1111";
                vga_b <= "0000";
            -- Ve chuong ngai vat (Mau do)
            elsif (pix_x >= obs_x and pix_x < obs_x + OBS_W) and
                  (pix_y >= OBS_Y and pix_y < OBS_Y + OBS_H) then
                vga_r <= "1111";
                vga_g <= "0000";
                vga_b <= "0000";
            -- Ve mat dat (Mau xanh la)
            elsif pix_y >= GROUND_Y then
                vga_r <= "0000";
                vga_g <= "1111";
                vga_b <= "0000";
            -- Nen troi (Mau xanh duong dam)
            else
                vga_r <= "0001";
                vga_g <= "0010";
                vga_b <= "0110";
            end if;
        end if;
    end process;
end Behavioral;
