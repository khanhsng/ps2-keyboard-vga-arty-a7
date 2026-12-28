library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity tb_game_top is
end tb_game_top;

architecture Behavioral of tb_game_top is
    signal clk_100MHz : std_logic := '0';
    signal reset_btn  : std_logic := '1';
    signal ps2_clk    : std_logic := '1';
    signal ps2_data   : std_logic := '1';
    signal led        : std_logic_vector(3 downto 0);
    signal hsync      : std_logic;
    signal vsync      : std_logic;
    signal vga_r      : std_logic_vector(3 downto 0);
    signal vga_g      : std_logic_vector(3 downto 0);
    signal vga_b      : std_logic_vector(3 downto 0);

    constant CLK_PERIOD : time := 10 ns;
begin
    -- Khoi can kiem tra (DUT)
    U_DUT: entity work.game_top
        port map (
            clk_100MHz => clk_100MHz,
            reset_btn  => reset_btn,
            ps2_clk    => ps2_clk,
            ps2_data   => ps2_data,
            led        => led,
            hsync      => hsync,
            vsync      => vsync,
            vga_r      => vga_r,
            vga_g      => vga_g,
            vga_b      => vga_b
        );

    -- Tao clock he thong 100 MHz
    clk_100MHz <= not clk_100MHz after CLK_PERIOD / 2;

    -- =========================================================================
    -- 1. Kiem tra thong so timing cua HSYNC va VSYNC
    -- =========================================================================
    hsync_check: process
        variable t_fall    : time := 0 ns;
        variable prev_fall : time := 0 ns;
        variable seen      : boolean := false;
    begin
        wait until reset_btn = '0';
        loop
            wait until falling_edge(hsync);
            t_fall := now;
            if seen then
                assert (t_fall - prev_fall) = 32000 ns
                    report "LOI: Chu ky HSYNC sai! Do duoc = " & time'image(t_fall - prev_fall)
                    severity error;
            end if;
            prev_fall := t_fall;
            seen := true;

            wait until rising_edge(hsync);
            assert (now - t_fall) = 3840 ns
                report "LOI: Do rong xung HSYNC sai! Do duoc = " & time'image(now - t_fall)
                severity error;
        end loop;
    end process;

    vsync_check: process
        variable t_fall    : time := 0 ns;
        variable prev_fall : time := 0 ns;
        variable seen      : boolean := false;
    begin
        wait until reset_btn = '0';
        loop
            wait until falling_edge(vsync);
            t_fall := now;
            if seen then
                assert (t_fall - prev_fall) = 16800 us
                    report "LOI: Chu ky VSYNC sai! Do duoc = " & time'image(t_fall - prev_fall)
                    severity error;
            end if;
            prev_fall := t_fall;
            seen := true;

            wait until rising_edge(vsync);
            assert (now - t_fall) = 64 us
                report "LOI: Do rong xung VSYNC sai! Do duoc = " & time'image(now - t_fall)
                severity error;
        end loop;
    end process;

    -- =========================================================================
    -- 2. Kiem tra vung blanking va dem so pixel nhan vat / vat can moi frame
    -- =========================================================================
    pixel_check: process(clk_100MHz)
        variable vs_prev       : std_logic := '1';
        variable frame_idx     : integer := 0;
        variable yellow_cycles : integer := 0;
        variable red_cycles    : integer := 0;
    begin
        if rising_edge(clk_100MHz) then
            if reset_btn = '1' then
                vs_prev       := '1';
                frame_idx     := 0;
                yellow_cycles := 0;
                red_cycles    := 0;
            else
                -- Trong vung xung dong bo HSYNC/VSYNC, RGB bat buoc bang 0
                if hsync = '0' or vsync = '0' then
                    assert (vga_r = "0000" and vga_g = "0000" and vga_b = "0000")
                        report "LOI: Co mau RGB khac 0 trong vung dong bo HSYNC/VSYNC!"
                        severity error;
                end if;

                -- Dem so chu ky 100MHz (moi pixel = 4 chu ky)
                if vga_r = "1111" and vga_g = "1111" and vga_b = "0000" then
                    yellow_cycles := yellow_cycles + 1;
                elsif vga_r = "1111" and vga_g = "0000" and vga_b = "0000" then
                    red_cycles := red_cycles + 1;
                end if;

                -- Ket thuc 1 khung hinh khi VSYNC xuong muc 0
                if vs_prev = '1' and vsync = '0' then
                    frame_idx := frame_idx + 1;
                    report "Frame " & integer'image(frame_idx) &
                           " | yellow_px=" & integer'image(yellow_cycles / 4) &
                           " | red_px=" & integer'image(red_cycles / 4)
                        severity note;

                    if frame_idx = 1 or frame_idx = 2 or frame_idx = 4 or frame_idx = 5 then
                        assert yellow_cycles = 3840 -- 24 x 40 = 960 px
                            report "LOI Frame " & integer'image(frame_idx) &
                                   ": Ky vong 960 px vang, thuc te = " & integer'image(yellow_cycles / 4)
                            severity error;
                    elsif frame_idx = 3 then
                        assert yellow_cycles = 1920 -- 24 x 20 = 480 px (dang cui)
                            report "LOI Frame 3 (cui): Ky vong 480 px vang, thuc te = " &
                                   integer'image(yellow_cycles / 4)
                            severity error;
                    end if;

                    if frame_idx <= 5 then
                        assert red_cycles = 2400 -- 20 x 30 = 600 px
                            report "LOI Frame " & integer'image(frame_idx) &
                                   ": Ky vong 600 px do, thuc te = " & integer'image(red_cycles / 4)
                            severity error;
                    end if;

                    yellow_cycles := 0;
                    red_cycles    := 0;
                end if;

                vs_prev := vsync;
            end if;
        end if;
    end process;

    -- =========================================================================
    -- 3. Kich ban gia lap ban phim PS/2 (tong thoi gian ~85 ms)
    -- =========================================================================
    stim_proc: process
        procedure send_ps2_byte(
            constant data       : in std_logic_vector(7 downto 0);
            constant bad_parity : in boolean := false
        ) is
            variable p     : std_logic := '1';
            variable frame : std_logic_vector(10 downto 0);
        begin
            for i in 0 to 7 loop
                p := p xor data(i);
            end loop;
            if bad_parity then
                p := not p;
            end if;

            frame := '1' & p & data & '0'; -- Stop & Parity & Data[7:0] & Start

            for i in 0 to 10 loop
                ps2_data <= frame(i);
                wait for 20 us;
                ps2_clk <= '0';
                wait for 40 us;
                ps2_clk <= '1';
                wait for 20 us;
            end loop;

            ps2_data <= '1';
            wait for 150 us; -- Khoang nghi giua 2 byte
        end procedure;
    begin
        -- Reset ban dau 1 us
        reset_btn <= '1';
        wait for 1 us;
        reset_btn <= '0';
        wait for 50 us;

        -- 1. Nhan/nha W (1D) -> led = "1000" roi "0000"
        send_ps2_byte(x"1D");
        assert led = "1000" report "LOI: Nhan W, ky vong led=1000" severity error;
        send_ps2_byte(x"F0");
        send_ps2_byte(x"1D");
        assert led = "0000" report "LOI: Nha W, ky vong led=0000" severity error;

        -- 2. Nhan/nha A (1C) -> led = "0100" roi "0000"
        send_ps2_byte(x"1C");
        assert led = "0100" report "LOI: Nhan A, ky vong led=0100" severity error;
        send_ps2_byte(x"F0");
        send_ps2_byte(x"1C");
        assert led = "0000" report "LOI: Nha A, ky vong led=0000" severity error;

        -- 3. Gui frame loi Parity (W bi sai parity) -> led phai giu "0000"
        send_ps2_byte(x"1D", true);
        assert led = "0000" report "LOI: Frame sai Parity khong bi bo qua!" severity error;

        -- 4. Gui phim mo rong Mute (E0 23 / E0 F0 23) -> khong duoc kich nham D
        send_ps2_byte(x"E0");
        send_ps2_byte(x"23");
        assert led = "0000" report "LOI: Phim mo rong E0 23 bi nhan nham thanh D!" severity error;
        send_ps2_byte(x"E0");
        send_ps2_byte(x"F0");
        send_ps2_byte(x"23");
        assert led = "0000" report "LOI: Nha phim mo rong E0 F0 23!" severity error;

        -- 5. Giu dong thoi A + D qua frame_tick #1 (~15.68 ms) -> nhan vat dung yen
        send_ps2_byte(x"1C");
        send_ps2_byte(x"23");
        assert led = "0101" report "LOI: Giu A+D, ky vong led=0101" severity error;
        wait until falling_edge(vsync); -- frame_tick #1
        wait for 1 us;
        send_ps2_byte(x"F0");
        send_ps2_byte(x"1C");
        send_ps2_byte(x"F0");
        send_ps2_byte(x"23");
        assert led = "0000" report "LOI: Nha A+D, ky vong led=0000" severity error;

        -- 6. Giu S qua frame_tick #2 (~32.48 ms) -> Frame 3 phai cui (480 px vang)
        send_ps2_byte(x"1B");
        assert led = "0010" report "LOI: Nhan S, ky vong led=0010" severity error;
        wait until falling_edge(vsync); -- frame_tick #2
        wait for 1 us;

        -- 7. Giu S + nhan them D va Space -> nhay tu tu the cui va di sang phai
        send_ps2_byte(x"23");
        send_ps2_byte(x"29");
        assert led = "0011" report "LOI: Giu S+D+Space, ky vong led=0011" severity error;
        wait until falling_edge(vsync); -- frame_tick #3 (dung day + bat dau nhay)
        wait until falling_edge(vsync); -- frame_tick #4 (len toi char_y=348, char_x=108)
        wait for 1 us;

        -- Nha S, D, Space truoc khi het frame 5
        send_ps2_byte(x"F0");
        send_ps2_byte(x"1B");
        send_ps2_byte(x"F0");
        send_ps2_byte(x"23");
        send_ps2_byte(x"F0");
        send_ps2_byte(x"29");
        assert led = "0000" report "LOI: Nha S+D+Space, ky vong led=0000" severity error;

        -- Cho ket thuc frame 5 (~82.9 ms)
        wait until falling_edge(vsync);
        wait for 10 us;

        report "=== HOAN TAT KIEM TRA MO PHONG (xem lai xem co dong Error nao khong) ==="
            severity note;
        wait;
    end process;
end Behavioral;
