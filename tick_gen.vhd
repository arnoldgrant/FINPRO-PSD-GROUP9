-- =============================================================================
-- tick_gen.vhd
-- Clock-enable generator: menghasilkan pulsa 1 clock setiap DIV clock.
-- (Jangan bikin clock baru dari counter, pakai clock-enable seperti ini.)
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;

entity tick_gen is
  generic (
    DIV : positive := 125_000_000      -- 125 MHz / DIV = frekuensi tick
  );
  port (
    clk  : in  std_logic;
    rst  : in  std_logic;
    tick : out std_logic
  );
end entity;

architecture rtl of tick_gen is
  signal cnt : natural range 0 to DIV - 1 := 0;
begin
  process(clk)
  begin
    if rising_edge(clk) then
      tick <= '0';
      if rst = '1' then
        cnt <= 0;
      elsif cnt = DIV - 1 then
        cnt  <= 0;
        tick <= '1';
      else
        cnt <= cnt + 1;
      end if;
    end if;
  end process;
end architecture;
