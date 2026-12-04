-- =============================================================================
-- seg7_decoder.vhd
-- Kode karakter (char_t) -> pola segmen.
-- seg(0)=a, seg(1)=b, ... seg(6)=g ; '1' = segmen menyala (active-high)
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.puzzle_pkg.all;

entity seg7_decoder is
  port (
    ch  : in  char_t;
    seg : out std_logic_vector(6 downto 0)
  );
end entity;

architecture rtl of seg7_decoder is
begin
  process(ch)
  begin
    case to_integer(ch) is      --  "gfedcba"
      when 0      => seg <= "0111111";
      when 1      => seg <= "0000110";
      when 2      => seg <= "1011011";
      when 3      => seg <= "1001111";
      when 4      => seg <= "1100110";
      when 5      => seg <= "1101101";
      when 6      => seg <= "1111101";
      when 7      => seg <= "0000111";
      when 8      => seg <= "1111111";
      when 9      => seg <= "1101111";
      when 10     => seg <= "1110111";  -- A
      when 11     => seg <= "1111100";  -- b
      when 12     => seg <= "0111001";  -- C
      when 13     => seg <= "1011110";  -- d
      when 14     => seg <= "1111001";  -- E
      when 15     => seg <= "1110001";  -- F
      when 16     => seg <= "1000000";  -- -
      when 18     => seg <= "1110011";  -- P
      when 19     => seg <= "0111000";  -- L
      when 20     => seg <= "1010000";  -- r
      when 21     => seg <= "1110100";  -- h
      when 22     => seg <= "1011100";  -- o
      when 23     => seg <= "1111000";  -- t
      when others => seg <= "0000000";  -- blank
    end case;
  end process;
end architecture;
