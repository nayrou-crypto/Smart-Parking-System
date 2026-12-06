-- =====================================================================
-- barrier_fsm : machine a etats de la barriere
--   FERMEE -> OUVERT_ENTREE / OUVERT_SORTIE / REFUS -> FERMEE
-- =====================================================================
library ieee;
use ieee.std_logic_1164.all;

entity barrier_fsm is
  generic (
    OPEN_TICKS   : positive range 1 to 15 := 3;  -- secondes d'ouverture
    REFUSE_TICKS : positive range 1 to 15 := 2   -- secondes de refus
  );
  port (
    clk, rst     : in  std_logic;
    tick_1hz     : in  std_logic;
    entry_req    : in  std_logic;   -- impulsion capteur d'entree
    exit_req     : in  std_logic;   -- impulsion capteur de sortie
    full         : in  std_logic;
    has_cars     : in  std_logic;
    barrier_open : out std_logic
  );
end entity;

architecture rtl of barrier_fsm is
  type state_t is (FERMEE, OUVERT_ENTREE, OUVERT_SORTIE, REFUS);
  signal state : state_t := FERMEE;
  signal timer : integer range 0 to 15 := 0;
begin
  process (clk)
  begin
    if rising_edge(clk) then
      if rst = '1' then
        state <= FERMEE; timer <= 0;
      else
        case state is
          when FERMEE =>
            timer <= 0;
            if entry_req = '1' then
              if full = '1' then state <= REFUS;
              else state <= OUVERT_ENTREE; end if;
            elsif exit_req = '1' and has_cars = '1' then
              state <= OUVERT_SORTIE;
            end if;

          when OUVERT_ENTREE | OUVERT_SORTIE =>
            if tick_1hz = '1' then
              if timer = OPEN_TICKS - 1 then state <= FERMEE; timer <= 0;
              else timer <= timer + 1; end if;
            end if;

          when REFUS =>
            if tick_1hz = '1' then
              if timer = REFUSE_TICKS - 1 then state <= FERMEE; timer <= 0;
              else timer <= timer + 1; end if;
            end if;
        end case;
      end if;
    end if;
  end process;

  barrier_open <= '1' when (state = OUVERT_ENTREE or state = OUVERT_SORTIE) else '0';
end architecture;
