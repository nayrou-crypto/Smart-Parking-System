-- =====================================================================
-- Testbench ModelSim / Questa : scenario complet du Smart Parking
-- Temps accelere : 1 "seconde" = 1000 cycles = 20 us
-- Les erreurs sont signalees par "assert ... severity error".
-- =====================================================================
library ieee;
use ieee.std_logic_1164.all;
use work.parking_pkg.all;

entity tb_smart_parking is
end entity;

architecture sim of tb_smart_parking is
  constant T_CLK   : time := 20 ns;
  constant ONE_SEC : time := 1000 * T_CLK;

  signal clk  : std_logic := '0';
  signal sw   : std_logic_vector(7 downto 0) := (others => '0');
  signal btn  : std_logic_vector(3 downto 0) := (others => '0');
  signal led  : std_logic_vector(7 downto 0);
  signal seg  : std_logic_vector(7 downto 0);
  signal an   : std_logic_vector(3 downto 0);
  signal done : boolean := false;
begin
  clk <= not clk after T_CLK / 2 when not done;

  uut : entity work.smart_parking_top
    generic map (
      DIV_1HZ => 1000, DIV_4HZ => 250, DIV_SCAN => 10,
      DEBOUNCE_CYCLES => 4, OPEN_TICKS => 3, REFUSE_TICKS => 2,
      FEE_PERIOD => 10)
    port map (clk => clk, sw => sw, btn => btn, led => led, seg => seg, an => an);

  stim : process
    -- Les procedures sont declarees DANS le process : elles peuvent
    -- ainsi piloter les signaux btn et sw.
    procedure press_btn (idx : in integer) is
    begin
      btn(idx) <= '1'; wait for 30 * T_CLK;
      btn(idx) <= '0'; wait for 30 * T_CLK;
    end procedure;

    -- Verifie le contenu d'un afficheur (idx 0 = droite, 3 = gauche)
    procedure check_digit (idx : in integer; code : in integer; msg : in string) is
      variable pat : std_logic_vector(3 downto 0) := "1111";
    begin
      pat(idx) := '0';
      wait until an = pat for 10 us;
      wait for 10 ns;
      assert seg = ('1' & not SEG_TABLE(code))
        report "ERREUR afficheur " & integer'image(idx) & " : " & msg
        severity error;
    end procedure;

    -- Un vehicule se presente, la barriere s'ouvre, il se gare sur la place idx
    procedure car_arrives (idx : in integer) is
    begin
      press_btn(0);
      assert led(4) = '1' report "ERREUR : la barriere devrait s'ouvrir" severity error;
      wait for 3 * ONE_SEC + 2 us;
      assert led(4) = '0' report "ERREUR : la barriere devrait se refermer" severity error;
      sw(idx) <= '1';
      wait for 2 us;
    end procedure;
  begin
    report "=== Debut de la simulation Smart Parking ===";

    -- 1) Reset (BTN3)
    btn(3) <= '1'; wait for 10 * T_CLK; btn(3) <= '0';
    wait for 2 us;
    check_digit(0, 4, "parking vide : 4 places libres");
    check_digit(3, 1, "guidage vers la place 1");
    assert led(5) = '0' report "ERREUR : parking vide ne doit pas etre plein" severity error;

    -- 2) Deux vehicules entrent
    car_arrives(0);
    check_digit(0, 3, "3 places libres");
    check_digit(3, 2, "guidage vers la place 2");
    car_arrives(1);
    check_digit(0, 2, "2 places libres");

    -- 3) Reservation de la place 4 (SW5)
    sw(5) <= '1'; wait for 2 us;
    check_digit(0, 1, "reservation : 1 place libre pour les visiteurs");
    assert led(6) = '1' report "ERREUR : LED reservation" severity error;
    sw(5) <= '0'; wait for 2 us;
    check_digit(0, 2, "fin reservation : 2 places libres");

    -- 4) Le parking se remplit -> FULL
    car_arrives(2);
    car_arrives(3);
    assert led(5) = '1' report "ERREUR : parking plein non detecte" severity error;
    check_digit(3, CODE_F, "affichage F de FULL");
    check_digit(0, CODE_L, "affichage L de FULL");

    -- 5) Entree refusee quand le parking est plein
    press_btn(0);
    assert led(4) = '0' report "ERREUR : barriere ouverte alors que plein" severity error;
    wait for 3 * ONE_SEC;

    -- 6) Un vehicule sort
    press_btn(1);
    assert led(4) = '1' report "ERREUR : barriere sortie non ouverte" severity error;
    wait for 3 * ONE_SEC + 2 us;
    assert led(4) = '0' report "ERREUR : barriere sortie non refermee" severity error;
    sw(3) <= '0'; wait for 2 us;
    assert led(5) = '0' report "ERREUR : FULL devrait disparaitre" severity error;
    check_digit(0, 1, "1 place libre apres la sortie");

    -- 7) Duree et tarif (SW6 = 1, SW7 = 1) : place 1 regaree a nouveau
    sw(6) <= '1'; sw(7) <= '1';
    sw(0) <= '0'; wait for 2 us;
    sw(0) <= '1';
    wait for 15 * ONE_SEC;           -- tarif = 1 + 15/10 = 2
    check_digit(3, 1, "place 1 selectionnee");
    check_digit(1, 0, "dizaines du tarif");
    check_digit(0, 2, "tarif = 2 apres 15 s");

    sw(7) <= '0'; wait for 2 us;     -- affichage de la duree
    check_digit(2, 0, "centaines de la duree");

    -- 8) Place suivante (BTN2)
    press_btn(2);
    check_digit(3, 2, "place 2 selectionnee");

    report "=== Fin de la simulation : verifier l'absence de messages ERREUR ===";
    done <= true;
    wait;
  end process;
end architecture;
