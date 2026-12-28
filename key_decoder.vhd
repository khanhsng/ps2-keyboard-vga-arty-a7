library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity key_decoder is
    Port (
        clk_100MHz : in  STD_LOGIC;
        reset      : in  STD_LOGIC;
        rx_done    : in  STD_LOGIC;
        scan_code  : in  STD_LOGIC_VECTOR(7 downto 0);
        key_w      : out STD_LOGIC;
        key_a      : out STD_LOGIC;
        key_s      : out STD_LOGIC;
        key_d      : out STD_LOGIC;
        key_space  : out STD_LOGIC
    );
end key_decoder;

architecture Behavioral of key_decoder is
    signal is_break : std_logic := '0';
    signal is_ext   : std_logic := '0';
    signal w_reg, a_reg, s_reg, d_reg, space_reg : std_logic := '0';
begin
    process(clk_100MHz, reset)
    begin
        if reset = '1' then
            is_break  <= '0';
            is_ext    <= '0';
            w_reg     <= '0';
            a_reg     <= '0';
            s_reg     <= '0';
            d_reg     <= '0';
            space_reg <= '0';
        elsif rising_edge(clk_100MHz) then
            if rx_done = '1' then
                if scan_code = x"E0" then
                    is_ext <= '1';
                elsif scan_code = x"F0" then
                    is_break <= '1';
                else
                    if is_ext = '0' then
                        case scan_code is
                            when x"1D" => w_reg     <= not is_break; -- W
                            when x"1C" => a_reg     <= not is_break; -- A
                            when x"1B" => s_reg     <= not is_break; -- S
                            when x"23" => d_reg     <= not is_break; -- D
                            when x"29" => space_reg <= not is_break; -- Space
                            when others => null;
                        end case;
                    end if;
                    is_break <= '0';
                    is_ext   <= '0';
                end if;
            end if;
        end if;
    end process;

    key_w     <= w_reg;
    key_a     <= a_reg;
    key_s     <= s_reg;
    key_d     <= d_reg;
    key_space <= space_reg;
end Behavioral;
