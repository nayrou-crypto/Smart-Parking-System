-- =====================================================================
-- clk_divider : genere 3 impulsions (1 cycle d'horloge de large)
--   tick_1hz  : base de temps "seconde"
--   tick_4hz  : clignotement
--   tick_scan : balayage des afficheurs 7 segments
-- Les diviseurs sont des generics pour accelerer la simulation.
-- =====================================================================
library ieee;
use ieee.std_logic_1164.all;

entity clk_divider is
  generic (
    DIV_1HZ  : positive := 100_000_000;   -- Nexys 3 : horloge 100 MHz
    DIV_4HZ  : positive := 25_000_000;
    DIV_SCAN : positive := 100_000
  );
  port (
    clk, rst  : in  std_logic;
    tick_1hz  : out std_logic;
    tick_4hz  : out std_logic;
    tick_scan : out std_logic
  );
end entity;

architecture rtl of clk_divider is
  signal c1 : integer range 0 to DIV_1HZ - 1  := 0;
  signal c4 : integer range 0 to DIV_4HZ - 1  := 0;
  signal cs : integer range 0 to DIV_SCAN - 1 := 0;
begin
  process (clk)
  begin
    if rising_edge(clk) then
      tick_1hz <= '0'; tick_4hz <= '0'; tick_scan <= '0';
      if rst = '1' then
        c1 <= 0; c4 <= 0; cs <= 0;
      else
        if c1 = DIV_1HZ - 1 then c1 <= 0; tick_1hz <= '1';
        else c1 <= c1 + 1; end if;

        if c4 = DIV_4HZ - 1 then c4 <= 0; tick_4hz <= '1';
        else c4 <= c4 + 1; end if;

        if cs = DIV_SCAN - 1 then cs <= 0; tick_scan <= '1';
        else cs <= cs + 1; end if;
      end if;
    end if;
  end process;
end architecture;
