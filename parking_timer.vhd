-- =====================================================================
-- parking_timer : duree de stationnement et tarif de chaque place
--   * demarre a l'arrivee (front montant du capteur), tarif = 1 des l'arrivee
--   * +1 de tarif toutes les FEE_PERIOD secondes
--   * a la sortie, les valeurs restent figees ("ticket de sortie")
-- =====================================================================
library ieee;
use ieee.std_logic_1164.all;

entity parking_timer is
  generic (FEE_PERIOD : positive range 1 to 255 := 10);
  port (
    clk, rst : in  std_logic;
    tick_1hz : in  std_logic;
    sensors  : in  std_logic_vector(3 downto 0);
    sel      : in  integer range 0 to 3;
    time_sel : out integer range 0 to 999;
    fee_sel  : out integer range 0 to 99
  );
end entity;

architecture rtl of parking_timer is
  type time_arr is array (0 to 3) of integer range 0 to 999;
  type fee_arr  is array (0 to 3) of integer range 0 to 99;
  type sub_arr  is array (0 to 3) of integer range 0 to 255;
  signal t    : time_arr := (others => 0);
  signal f    : fee_arr  := (others => 0);
  signal sub  : sub_arr  := (others => 0);
  signal prev : std_logic_vector(3 downto 0) := (others => '0');
begin
  process (clk)
  begin
    if rising_edge(clk) then
      prev <= sensors;
      if rst = '1' then
        t <= (others => 0); f <= (others => 0); sub <= (others => 0);
      else
        for i in 0 to 3 loop
          if sensors(i) = '1' and prev(i) = '0' then      -- arrivee
            t(i) <= 0; sub(i) <= 0; f(i) <= 1;
          elsif sensors(i) = '1' and tick_1hz = '1' then   -- stationnement
            if t(i) < 999 then t(i) <= t(i) + 1; end if;
            if sub(i) = FEE_PERIOD - 1 then
              sub(i) <= 0;
              if f(i) < 99 then f(i) <= f(i) + 1; end if;
            else
              sub(i) <= sub(i) + 1;
            end if;
          end if;                                          -- place libre : on fige
        end loop;
      end if;
    end if;
  end process;

  time_sel <= t(sel);
  fee_sel  <= f(sel);
end architecture;
