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
