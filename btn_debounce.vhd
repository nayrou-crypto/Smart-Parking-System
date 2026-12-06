-- =====================================================================
-- btn_debounce : synchronisation + anti-rebond + detection de front
--   level : etat stable du bouton
--   pulse : impulsion d'un cycle a l'appui
-- =====================================================================
library ieee;
use ieee.std_logic_1164.all;

entity btn_debounce is
  generic (CYCLES : positive := 1_000_000);  -- 10 ms a 100 MHz
  port (
    clk, rst : in  std_logic;
    btn_in   : in  std_logic;
    level    : out std_logic;
    pulse    : out std_logic
  );
end entity;

architecture rtl of btn_debounce is
  signal s0, s1, stable, stable_d : std_logic := '0';
  signal cnt : integer range 0 to CYCLES := 0;
begin
  process (clk)
  begin
    if rising_edge(clk) then
      s0 <= btn_in;
      s1 <= s0;
      if rst = '1' then
        cnt <= 0; stable <= '0'; stable_d <= '0';
      else
        stable_d <= stable;
        if s1 = stable then
          cnt <= 0;
        elsif cnt = CYCLES then
          stable <= s1; cnt <= 0;
        else
          cnt <= cnt + 1;
        end if;
      end if;
    end if;
  end process;

  level <= stable;
  pulse <= stable and not stable_d;
end architecture;
