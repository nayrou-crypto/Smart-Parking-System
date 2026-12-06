-- SMART PARKING SYSTEM - Nexys 3 - conception seule (pour Xilinx ISE, sans testbench)

-- ------------------------- parking_pkg -------------------------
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

-- ------------------------- clk_divider -------------------------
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

-- ------------------------- btn_debounce -------------------------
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

-- ------------------------- place_manager -------------------------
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

-- ------------------------- barrier_fsm -------------------------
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

-- ------------------------- parking_timer -------------------------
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

-- ------------------------- seg7_mux -------------------------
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

-- ------------------------- smart_parking_top -------------------------
-- =====================================================================
-- smart_parking_top : Smart Parking System sur Spartan-3 Starter Board
--
--  SW0..SW3 : capteurs des places 1..4 (1 = occupee)
--  SW5      : reservation de la place 4 (bloquee pour les visiteurs)
--  SW6      : 0 = infos parking | 1 = temps / tarif d'une place
--  SW7      : (si SW6=1) 0 = duree en s | 1 = tarif
--  btn0 = BTNL : capteur d'entree     btn1 = BTNR : capteur de sortie
--  btn2 = BTNU : place suivante (mode temps/tarif)   btn3 = BTNS (centre) : reset
--
--  LD0..LD3 : places occupees (la 1ere place libre clignote = guidage)
--  LD4 : barriere ouverte   LD5 : parking plein   LD6 : reservation active
-- =====================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.parking_pkg.all;

entity smart_parking_top is
  generic (
    DIV_1HZ         : positive := 100_000_000;  -- Nexys 3 : horloge 100 MHz
    DIV_4HZ         : positive := 25_000_000;
    DIV_SCAN        : positive := 100_000;
    DEBOUNCE_CYCLES : positive := 1_000_000;
    OPEN_TICKS      : positive := 3;
    REFUSE_TICKS    : positive := 2;
    FEE_PERIOD      : positive := 10
  );
  port (
    clk : in  std_logic;
    sw  : in  std_logic_vector(7 downto 0);
    btn : in  std_logic_vector(3 downto 0);
    led : out std_logic_vector(7 downto 0);
    seg : out std_logic_vector(7 downto 0);
    an  : out std_logic_vector(3 downto 0)
  );
end entity;

architecture rtl of smart_parking_top is
  -- synchronisation des entrees asynchrones
  signal sw_m, sw_s : std_logic_vector(7 downto 0) := (others => '0');
  signal rst_m, rst : std_logic := '0';

  signal sensors : std_logic_vector(3 downto 0);
  signal reserved, mode_sel, show_fee : std_logic;

  signal tick_1hz, tick_4hz, tick_scan : std_logic;
  signal entry_p, exit_p, sel_p        : std_logic;

  signal free_count, occ_count : integer range 0 to 4;
  signal first_free            : integer range 0 to 3;
  signal has_free, full        : std_logic;

  signal barrier_open, has_cars : std_logic;

  signal sel      : integer range 0 to 3 := 0;
  signal time_sel : integer range 0 to 999;
  signal fee_sel  : integer range 0 to 99;

  signal blink : std_logic := '0';
  signal d3, d2, d1, d0 : std_logic_vector(3 downto 0);
begin
  ----------------------------------------------------------------------
  -- Synchroniseurs
  ----------------------------------------------------------------------
  process (clk)
  begin
    if rising_edge(clk) then
      sw_m  <= sw;     sw_s <= sw_m;
      rst_m <= btn(3); rst  <= rst_m;
    end if;
  end process;

  sensors  <= sw_s(3 downto 0);
  reserved <= sw_s(5);
  mode_sel <= sw_s(6);
  show_fee <= sw_s(7);

  ----------------------------------------------------------------------
  -- Instances
  ----------------------------------------------------------------------
  u_div : entity work.clk_divider
    generic map (DIV_1HZ => DIV_1HZ, DIV_4HZ => DIV_4HZ, DIV_SCAN => DIV_SCAN)
    port map (clk => clk, rst => rst, tick_1hz => tick_1hz,
              tick_4hz => tick_4hz, tick_scan => tick_scan);

  u_db_entry : entity work.btn_debounce
    generic map (CYCLES => DEBOUNCE_CYCLES)
    port map (clk => clk, rst => rst, btn_in => btn(0), level => open, pulse => entry_p);

  u_db_exit : entity work.btn_debounce
    generic map (CYCLES => DEBOUNCE_CYCLES)
    port map (clk => clk, rst => rst, btn_in => btn(1), level => open, pulse => exit_p);

  u_db_sel : entity work.btn_debounce
    generic map (CYCLES => DEBOUNCE_CYCLES)
    port map (clk => clk, rst => rst, btn_in => btn(2), level => open, pulse => sel_p);

  u_places : entity work.place_manager
    port map (sensors => sensors, reserved => reserved, avail => open,
              free_count => free_count, occ_count => occ_count,
              first_free => first_free, has_free => has_free, full => full);

  -- une sortie n'est possible que s'il y a au moins une voiture
  has_cars <= '1' when occ_count > 0 else '0';

  u_barrier : entity work.barrier_fsm
    generic map (OPEN_TICKS => OPEN_TICKS, REFUSE_TICKS => REFUSE_TICKS)
    port map (clk => clk, rst => rst, tick_1hz => tick_1hz,
              entry_req => entry_p, exit_req => exit_p,
              full => full, has_cars => has_cars, barrier_open => barrier_open);

  u_timer : entity work.parking_timer
    generic map (FEE_PERIOD => FEE_PERIOD)
    port map (clk => clk, rst => rst, tick_1hz => tick_1hz, sensors => sensors,
              sel => sel, time_sel => time_sel, fee_sel => fee_sel);

  u_mux : entity work.seg7_mux
    port map (clk => clk, rst => rst, tick_scan => tick_scan,
              d3 => d3, d2 => d2, d1 => d1, d0 => d0, seg => seg, an => an);

  ----------------------------------------------------------------------
  -- Selection de la place affichee (BTN2) et clignotement
  ----------------------------------------------------------------------
  process (clk)
  begin
    if rising_edge(clk) then
      if rst = '1' then
        sel <= 0; blink <= '0';
      else
        if sel_p = '1' then
          if sel = 3 then sel <= 0; else sel <= sel + 1; end if;
        end if;
        if tick_4hz = '1' then blink <= not blink; end if;
      end if;
    end if;
  end process;

  ----------------------------------------------------------------------
  -- Contenu des afficheurs
  ----------------------------------------------------------------------
  process (mode_sel, show_fee, full, free_count, first_free,
           sel, time_sel, fee_sel)
    variable bt, bf : std_logic_vector(11 downto 0);
  begin
    bt := bin_to_bcd(time_sel);
    bf := bin_to_bcd(fee_sel);
    d3 <= to_code(CODE_BLANK); d2 <= to_code(CODE_BLANK);
    d1 <= to_code(CODE_BLANK); d0 <= to_code(CODE_BLANK);

    if mode_sel = '0' then
      if full = '1' then                       -- "FULL"
        d3 <= to_code(CODE_F); d2 <= to_code(CODE_U);
        d1 <= to_code(CODE_L); d0 <= to_code(CODE_L);
      else                                     -- "g -   n" : guidage / libres
        d3 <= to_code(first_free + 1);
        d2 <= to_code(CODE_DASH);
        d0 <= to_code(free_count);
      end if;
    else
      d3 <= to_code(sel + 1);                  -- numero de la place
      if show_fee = '0' then                   -- duree en secondes
        d2 <= bt(11 downto 8); d1 <= bt(7 downto 4); d0 <= bt(3 downto 0);
      else                                     -- tarif
        d1 <= bf(7 downto 4);  d0 <= bf(3 downto 0);
      end if;
    end if;
  end process;

  ----------------------------------------------------------------------
  -- LEDs
  ----------------------------------------------------------------------
  process (sensors, has_free, first_free, blink, barrier_open, full, reserved)
  begin
    led(3 downto 0) <= sensors;
    if has_free = '1' then led(first_free) <= blink; end if;   -- guidage
    led(4) <= barrier_open;
    led(5) <= full;
    led(6) <= reserved;
    led(7) <= '0';
  end process;
end architecture;
