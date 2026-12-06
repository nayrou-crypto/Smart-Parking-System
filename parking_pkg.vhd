-- =====================================================================
-- parking_pkg : constantes, table 7 segments et fonctions utilitaires
-- =====================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

package parking_pkg is
  -- Codes d'affichage (4 bits) : 0..9 = chiffres, puis lettres
  constant CODE_F     : integer := 10;
  constant CODE_U     : integer := 11;
  constant CODE_L     : integer := 12;
  constant CODE_E     : integer := 13;
  constant CODE_DASH  : integer := 14;
  constant CODE_BLANK : integer := 15;

  -- Segments (6 downto 0) = g f e d c b a ; '1' = segment allume
  type seg_table_t is array (0 to 15) of std_logic_vector(6 downto 0);
  constant SEG_TABLE : seg_table_t := (
    0  => "0111111", 1  => "0000110", 2  => "1011011", 3  => "1001111",
    4  => "1100110", 5  => "1101101", 6  => "1111101", 7  => "0000111",
    8  => "1111111", 9  => "1101111", 10 => "1110001", 11 => "0111110",
    12 => "0111000", 13 => "1111001", 14 => "1000000", 15 => "0000000");

  function to_code (n : integer) return std_logic_vector;
  -- Conversion binaire -> BCD (3 chiffres, valeur saturee a 999)
  function bin_to_bcd (v : integer) return std_logic_vector;
end package parking_pkg;

package body parking_pkg is

  function to_code (n : integer) return std_logic_vector is
  begin
    return std_logic_vector(to_unsigned(n, 4));
  end function;

  -- Version par soustractions successives (synthetisable sans diviseur)
  function bin_to_bcd (v : integer) return std_logic_vector is
    variable r   : integer range 0 to 1023 := 0;
    variable h   : integer range 0 to 15 := 0;
    variable t   : integer range 0 to 15 := 0;
    variable res : std_logic_vector(11 downto 0);
  begin
    if v > 999 then r := 999; else r := v; end if;
    h := 0;
    for i in 1 to 9 loop
      if r >= 100 then r := r - 100; h := h + 1; end if;
    end loop;
    t := 0;
    for i in 1 to 9 loop
      if r >= 10 then r := r - 10; t := t + 1; end if;
    end loop;
    res(11 downto 8) := std_logic_vector(to_unsigned(h, 4));
    res(7 downto 4)  := std_logic_vector(to_unsigned(t, 4));
    res(3 downto 0)  := std_logic_vector(to_unsigned(r, 4));
    return res;
  end function;

end package body parking_pkg;
