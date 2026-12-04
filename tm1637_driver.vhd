-- =============================================================================
-- tm1637_driver.vhd
-- Driver modul display 4-digit TM1637 (protokol serial 2 kabel: CLK + DIO).
--
-- Protokol (mirip I2C, tapi tanpa alamat & LSB first):
--   START : DIO turun saat CLK high
--   DATA  : 8 bit LSB dulu, DIO berubah saat CLK low, dibaca chip saat CLK naik
--   ACK   : clock ke-9, DIO dilepas (chip menarik low)
--   STOP  : DIO naik saat CLK high
--
-- Satu frame (diulang terus-menerus, ~2 ms per frame):
--   [START 0x40 STOP]                     data command, auto-increment address
--   [START 0xC0 d0 d1 d2 d3 STOP]          alamat 0 + 4 byte segmen
--   [START 0x88|BRIGHT STOP]               display ON + kecerahan
--
-- Format byte segmen: bit0=a ... bit6=g, bit7=titik (pada d1 = titik dua ':')
-- sda = '0' -> tarik DIO low, sda = '1' -> lepas DIO (jadi 'Z' di top level)
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tm1637_driver is
  generic (
    CLK_HZ  : natural := 125_000_000;
    TICK_HZ : natural := 100_000;          -- 1 langkah = 10 us -> bit ~33 kHz
    BRIGHT  : natural range 0 to 7 := 3    -- kecerahan 0..7
  );
  port (
    clk : in  std_logic;
    rst : in  std_logic;
    d0  : in  std_logic_vector(7 downto 0);  -- digit paling kiri
    d1  : in  std_logic_vector(7 downto 0);
    d2  : in  std_logic_vector(7 downto 0);
    d3  : in  std_logic_vector(7 downto 0);  -- digit paling kanan
    scl : out std_logic;                     -- ke pin CLK modul
    sda : out std_logic                      -- ke pin DIO modul (open-drain di top)
  );
end entity;

architecture rtl of tm1637_driver is
  constant DIV : natural := CLK_HZ / TICK_HZ;
  signal div_cnt : natural range 0 to DIV - 1 := 0;
  signal tick    : std_logic := '0';

  type st_t is (S_START1, S_START2, S_L1, S_L2, S_H,
                S_AL1, S_AL2, S_AH, S_P1, S_P2, S_P3, S_P4);
  signal st : st_t := S_P4;

  type bytes_t is array (0 to 6) of std_logic_vector(7 downto 0);
  signal frame : bytes_t := (others => (others => '0'));
  signal bidx  : natural range 0 to 6 := 6;
  signal bit_i : natural range 0 to 7 := 0;
  signal scl_r : std_logic := '1';
  signal sda_r : std_logic := '1';

  constant CMD_DATA : std_logic_vector(7 downto 0) := x"40";
  constant CMD_ADDR : std_logic_vector(7 downto 0) := x"C0";
  constant CMD_DISP : std_logic_vector(7 downto 0) :=
    std_logic_vector(to_unsigned(16#88# + BRIGHT, 8));

  -- byte terakhir dalam satu transaksi -> kirim STOP setelahnya
  function is_last(i : natural) return boolean is
  begin
    return i = 0 or i = 5 or i = 6;
  end function;
begin
  -- clock enable
  process(clk)
  begin
    if rising_edge(clk) then
      tick <= '0';
      if div_cnt = DIV - 1 then
        div_cnt <= 0;
        tick    <= '1';
      else
        div_cnt <= div_cnt + 1;
      end if;
    end if;
  end process;

  process(clk)
  begin
    if rising_edge(clk) then
      if rst = '1' then
        st    <= S_P4;
        bidx  <= 6;
        scl_r <= '1';
        sda_r <= '1';
      elsif tick = '1' then
        case st is
          -- START: DIO high -> low selagi CLK high
          when S_START1 =>
            scl_r <= '1';
            sda_r <= '1';
            st    <= S_START2;
          when S_START2 =>
            sda_r <= '0';
            bit_i <= 0;
            st    <= S_L1;

          -- 8 bit data, LSB first
          when S_L1 =>
            scl_r <= '0';
            st    <= S_L2;
          when S_L2 =>
            sda_r <= frame(bidx)(bit_i);
            st    <= S_H;
          when S_H =>
            scl_r <= '1';
            if bit_i = 7 then
              st <= S_AL1;
            else
              bit_i <= bit_i + 1;
              st    <= S_L1;
            end if;

          -- clock ke-9 (ACK): DIO dilepas, chip yang menarik low
          when S_AL1 =>
            scl_r <= '0';
            st    <= S_AL2;
          when S_AL2 =>
            sda_r <= '1';
            st    <= S_AH;
          when S_AH =>
            scl_r <= '1';
            if is_last(bidx) then
              st <= S_P1;
            else
              bidx  <= bidx + 1;
              bit_i <= 0;
              st    <= S_L1;
            end if;

          -- STOP: DIO low -> high selagi CLK high
          when S_P1 =>
            scl_r <= '0';
            st    <= S_P2;
          when S_P2 =>
            sda_r <= '0';
            st    <= S_P3;
          when S_P3 =>
            scl_r <= '1';
            st    <= S_P4;
          when S_P4 =>
            sda_r <= '1';
            if bidx = 6 then
              -- awal frame baru: ambil snapshot data supaya tidak "sobek"
              bidx  <= 0;
              frame <= (CMD_DATA, CMD_ADDR, d0, d1, d2, d3, CMD_DISP);
            else
              bidx <= bidx + 1;
            end if;
            st <= S_START1;
        end case;
      end if;
    end if;
  end process;

  scl <= scl_r;
  sda <= sda_r;
end architecture;
