-- =====================================================================
-- seg7_mux : multiplexage des 4 afficheurs 7 segments (anode commune,
-- segments et anodes actifs a l'etat bas)
--   seg(0)=A ... seg(6)=G, seg(7)=point decimal
--   an(0) = afficheur de droite, an(3) = afficheur de gauche
-- =====================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.parking_pkg.all;

entity seg7_mux is
  port (
    clk, rst, tick_scan : in std_logic;
    d3, d2, d1, d0      : in std_logic_vector(3 downto 0);
    seg                 : out std_logic_vector(7 downto 0);
    an                  : out std_logic_vector(3 downto 0)
  );
end entity;

architecture rtl of seg7_mux is
  signal cnt  : unsigned(1 downto 0) := (others => '0');
  signal code : std_logic_vector(3 downto 0);
begin
  process (clk)
  begin
    if rising_edge(clk) then
      if rst = '1' then cnt <= (others => '0');
      elsif tick_scan = '1' then cnt <= cnt + 1; end if;
    end if;
  end process;

  process (cnt, d0, d1, d2, d3)
  begin
    case cnt is
      when "00"   => code <= d0;
      when "01"   => code <= d1;
      when "10"   => code <= d2;
      when others => code <= d3;
    end case;
  end process;

  seg <= '1' & not SEG_TABLE(to_integer(unsigned(code)));

  process (cnt)
  begin
    an <= "1111";
    an(to_integer(cnt)) <= '0';
  end process;
end architecture;
