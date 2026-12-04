-- =============================================================================
-- top_puzzle.vhd  —  Top level untuk Zybo Z7-10 + modul display TM1637 4-digit
--
--   SW[3:0]  : input nilai (digit hex / biner / pola LED)
--   BTN0     : ENTER / konfirmasi
--   BTN1     : HINT (penalti -10 s)
--   BTN2     : VIEW (tahan: digit kiri juga menampilkan sisa waktu)
--   BTN3     : START / RESTART
--   LD0..LD3 : sisa nyawa / urutan puzzle memory
--   LD6 RGB  : status (biru main, merah salah, hijau menang)
--
--   Display TM1637:   [ puzzle | puzzle ] : [ waktu | waktu ]
--                       digit 0   digit 1     digit 2  digit 3
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.puzzle_pkg.all;

entity top_puzzle is
  port (
    clk    : in    std_logic;                     -- 125 MHz
    sw     : in    std_logic_vector(3 downto 0);
    btn    : in    std_logic_vector(3 downto 0);
    led    : out   std_logic_vector(3 downto 0);
    led6_r : out   std_logic;
    led6_g : out   std_logic;
    led6_b : out   std_logic;
    tm_clk : out   std_logic;                     -- ke pin CLK modul TM1637
    tm_dio : inout std_logic                      -- ke pin DIO modul TM1637
  );
end entity;

architecture rtl of top_puzzle is
  constant CLK_HZ : natural := 125_000_000;

  signal por_cnt   : unsigned(3 downto 0) := (others => '0');
  signal rst       : std_logic := '1';
  signal sw_s0     : std_logic_vector(3 downto 0) := (others => '0');
  signal sw_s1     : std_logic_vector(3 downto 0) := (others => '0');
  signal b_lvl     : std_logic_vector(3 downto 0);
  signal b_rise    : std_logic_vector(3 downto 0);
  signal tick_1hz  : std_logic;
  signal tick_fast : std_logic;
  signal rnd       : std_logic_vector(7 downto 0);
  signal ch1, ch0  : char_t;
  signal t_hi      : unsigned(3 downto 0);
  signal t_lo      : unsigned(3 downto 0);
  signal active    : std_logic;
  signal rgb       : std_logic_vector(2 downto 0);
  signal pwm_cnt   : unsigned(7 downto 0) := (others => '0');
  signal dim       : std_logic;

  signal seg_a, seg_b, seg_c, seg_d : std_logic_vector(6 downto 0);
  signal d0, d1, d2, d3             : std_logic_vector(7 downto 0);
  signal sda                        : std_logic;
  signal ch_thi, ch_tlo             : char_t;
begin
  -- Power-on reset singkat
  process(clk)
  begin
    if rising_edge(clk) then
      if por_cnt /= 15 then
        por_cnt <= por_cnt + 1;
        rst     <= '1';
      else
        rst <= '0';
      end if;
    end if;
  end process;

  -- Synchronizer untuk switch
  process(clk)
  begin
    if rising_edge(clk) then
      sw_s0 <= sw;
      sw_s1 <= sw_s0;
    end if;
  end process;

  gen_db : for i in 0 to 3 generate
    u_db : entity work.debounce
      generic map (CLK_HZ => CLK_HZ, MS => 10)
      port map (clk => clk, din => btn(i), level => b_lvl(i), rise => b_rise(i));
  end generate;

  u_t1 : entity work.tick_gen
    generic map (DIV => CLK_HZ)               -- 1 Hz
    port map (clk => clk, rst => rst, tick => tick_1hz);

  u_tf : entity work.tick_gen
    generic map (DIV => CLK_HZ / 4)           -- 4 Hz
    port map (clk => clk, rst => rst, tick => tick_fast);

  u_rng : entity work.lfsr8 port map (clk => clk, q => rnd);

  u_core : entity work.puzzle_fsm
    port map (
      clk       => clk,
      rst       => rst,
      tick_1hz  => tick_1hz,
      tick_fast => tick_fast,
      sw        => sw_s1,
      btn_enter => b_rise(0),
      btn_hint  => b_rise(1),
      btn_view  => b_lvl(2),
      btn_start => b_rise(3),
      rnd       => rnd,
      char1     => ch1,
      char0     => ch0,
      led       => led,
      rgb       => rgb,
      stage     => open,
      win       => open,
      lose      => open,
      rem_tens  => t_hi,
      rem_ones  => t_lo,
      active    => active
    );

  -- ---------------- Display TM1637 ----------------
  u_dec_a : entity work.seg7_decoder port map (ch => ch1,    seg => seg_a);
  u_dec_b : entity work.seg7_decoder port map (ch => ch0,    seg => seg_b);
  ch_thi <= hex_ch(t_hi);
  ch_tlo <= hex_ch(t_lo);
  u_dec_c : entity work.seg7_decoder port map (ch => ch_thi, seg => seg_c);
  u_dec_d : entity work.seg7_decoder port map (ch => ch_tlo, seg => seg_d);

  d0 <= '0'    & seg_a;
  d1 <= active & seg_b;     -- bit7 digit 1 = titik dua ':' (menyala saat main)
  d2 <= '0'    & seg_c;
  d3 <= '0'    & seg_d;

  u_tm : entity work.tm1637_driver
    generic map (CLK_HZ => CLK_HZ, BRIGHT => 3)
    port map (clk => clk, rst => rst, d0 => d0, d1 => d1, d2 => d2, d3 => d3,
              scl => tm_clk, sda => sda);

  -- DIO open-drain: hanya menarik low, selebihnya dilepas (pull-up di modul)
  tm_dio <= '0' when sda = '0' else 'Z';

  -- ---------------- LED RGB (diredupkan ~12%) ----------------
  process(clk)
  begin
    if rising_edge(clk) then
      pwm_cnt <= pwm_cnt + 1;
    end if;
  end process;
  dim    <= '1' when pwm_cnt < 32 else '0';
  led6_r <= rgb(2) and dim;
  led6_g <= rgb(1) and dim;
  led6_b <= rgb(0) and dim;
end architecture;
