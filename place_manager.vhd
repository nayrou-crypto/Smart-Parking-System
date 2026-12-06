-- =====================================================================
-- place_manager (combinatoire) : etat des 4 places
--   sensors : 1 = place occupee (reference du systeme)
--   reserved: 1 = la place 3 est reservee (bloquee pour les visiteurs)
--   first_free : place libre la plus proche de l'entree (guidage)
-- =====================================================================
library ieee;
use ieee.std_logic_1164.all;

entity place_manager is
  port (
    sensors    : in  std_logic_vector(3 downto 0);
    reserved   : in  std_logic;
    avail      : out std_logic_vector(3 downto 0);
    free_count : out integer range 0 to 4;
    occ_count  : out integer range 0 to 4;
    first_free : out integer range 0 to 3;
    has_free   : out std_logic;
    full       : out std_logic
  );
end entity;

architecture rtl of place_manager is
begin
  process (sensors, reserved)
    variable a     : std_logic_vector(3 downto 0);
    variable f, o  : integer range 0 to 4;
    variable ff    : integer range 0 to 3;
    variable found : boolean;
  begin
    a := not sensors;
    if reserved = '1' then a(3) := '0'; end if;
    f := 0; o := 0; ff := 0; found := false;
    for i in 0 to 3 loop
      if a(i) = '1' then
        f := f + 1;
        if not found then ff := i; found := true; end if;
      end if;
      if sensors(i) = '1' then o := o + 1; end if;
    end loop;
    avail      <= a;
    free_count <= f;
    occ_count  <= o;
    first_free <= ff;
    if found then has_free <= '1'; full <= '0';
    else          has_free <= '0'; full <= '1'; end if;
  end process;
end architecture;
