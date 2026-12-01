--------------------------------------------------------------------------------
-- Testbench: uart_tb
-- Тест 1: loopback - передавач -> приймач, 4 байти (0x55, 0xA3, 0xFF, 0x00).
-- Тест 2: приймач окремо - кадри на rx формуються "вручну" (імітація
--         зовнішнього пристрою), включно з кадром з помилковим стоп-бітом.
-- Результат перевірок виводиться через assert/report.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity uart_tb is
end entity uart_tb;

architecture sim of uart_tb is

  constant CLK_PERIOD   : time     := 20 ns;                -- 50 МГц
  constant CLKS_PER_BIT : positive := 434;                  -- 115200 бод
  constant BIT_PERIOD   : time     := CLK_PERIOD * CLKS_PER_BIT;

  type byte_array_t is array (0 to 3) of std_logic_vector(7 downto 0);
  constant TEST_BYTES : byte_array_t := (x"55", x"A3", x"FF", x"00");

  signal clk      : std_logic := '0';
  signal rst      : std_logic := '1';
  signal finished : boolean   := false;

  -- Передавач (DUT) та приймач у режимі loopback
  signal tx_start : std_logic := '0';
  signal tx_data  : std_logic_vector(7 downto 0) := (others => '0');
  signal tx_line  : std_logic;
  signal tx_busy  : std_logic;
  signal tx_done  : std_logic;
  signal lp_data  : std_logic_vector(7 downto 0);
  signal lp_valid : std_logic;
  signal lp_ferr  : std_logic;

  -- Приймач, на який тестбенч подає кадри вручну
  signal rx_man       : std_logic := '1';
  signal man_data     : std_logic_vector(7 downto 0);
  signal man_valid    : std_logic;
  signal man_ferr     : std_logic;
  signal man_cnt      : integer := 0;
  signal man_last     : std_logic_vector(7 downto 0) := (others => '0');
  signal man_ferr_lst : std_logic := '0';

  -- Формування UART-кадру на лінії (імітація зовнішнього передавача)
  procedure send_frame (
    signal   line     : out std_logic;
    constant b        : in  std_logic_vector(7 downto 0);
    constant stop_bit : in  std_logic) is
  begin
    line <= '0'; wait for BIT_PERIOD;                       -- старт-біт
    for i in 0 to 7 loop
      line <= b(i); wait for BIT_PERIOD;                    -- дані, LSB first
    end loop;
    line <= stop_bit; wait for BIT_PERIOD;                  -- стоп-біт
    line <= '1';
  end procedure;

begin

  -- Тактовий сигнал
  clk_gen : process
  begin
    while not finished loop
      clk <= '0'; wait for CLK_PERIOD / 2;
      clk <= '1'; wait for CLK_PERIOD / 2;
    end loop;
    wait;
  end process;

  -- Передавач (DUT)
  dut_tx : entity work.uart_tx
    generic map (CLKS_PER_BIT => CLKS_PER_BIT)
    port map (clk => clk, rst => rst, start => tx_start, data_in => tx_data,
              tx => tx_line, busy => tx_busy, done => tx_done);

  -- Приймач, під'єднаний до виходу передавача (loopback)
  dut_rx_loop : entity work.uart_rx
    generic map (CLKS_PER_BIT => CLKS_PER_BIT)
    port map (clk => clk, rst => rst, rx => tx_line, data_out => lp_data,
              data_valid => lp_valid, frame_err => lp_ferr);

  -- Приймач, яким керує тестбенч
  dut_rx_man : entity work.uart_rx
    generic map (CLKS_PER_BIT => CLKS_PER_BIT)
    port map (clk => clk, rst => rst, rx => rx_man, data_out => man_data,
              data_valid => man_valid, frame_err => man_ferr);

  -- Монітор: запам'ятовує останній байт, прийнятий "ручним" приймачем
  monitor : process (clk)
  begin
    if rising_edge(clk) then
      if man_valid = '1' then
        man_last     <= man_data;
        man_ferr_lst <= man_ferr;
        man_cnt      <= man_cnt + 1;
      end if;
    end if;
  end process;

  stimulus : process
    variable cnt_before : integer;
  begin
    -- Скидання
    rst <= '1';
    wait for 10 * CLK_PERIOD;
    rst <= '0';
    wait for 10 * CLK_PERIOD;

    -- Тест 1: loopback Tx -> Rx
    for i in TEST_BYTES'range loop
      wait until rising_edge(clk);
      tx_data  <= TEST_BYTES(i);
      tx_start <= '1';
      wait until rising_edge(clk);
      tx_start <= '0';
      wait until lp_valid = '1' for 2 ms;
      assert lp_valid = '1'
        report "TEST1: timeout, byte " & integer'image(i) & " not received" severity failure;
      assert lp_data = TEST_BYTES(i)
        report "TEST1: data mismatch, byte " & integer'image(i) severity failure;
      assert lp_ferr = '0'
        report "TEST1: frame error" severity failure;
      report "TEST1: byte " & integer'image(i) & " received OK";
      wait until tx_done = '1' for 2 ms;
      wait for 3 * CLK_PERIOD;
    end loop;

    -- Тест 2: окремий Rx, кадри формує тестбенч
    cnt_before := man_cnt;
    send_frame(rx_man, x"3C", '1');
    wait for 4 * CLK_PERIOD;
    assert man_cnt = cnt_before + 1 and man_last = x"3C" and man_ferr_lst = '0'
      report "TEST2: byte 0x3C received incorrectly" severity failure;
    report "TEST2: byte 0x3C received OK";

    cnt_before := man_cnt;
    send_frame(rx_man, x"C5", '1');
    wait for 4 * CLK_PERIOD;
    assert man_cnt = cnt_before + 1 and man_last = x"C5" and man_ferr_lst = '0'
      report "TEST2: byte 0xC5 received incorrectly" severity failure;
    report "TEST2: byte 0xC5 received OK";

    -- Тест 3: кадр з помилковим стоп-бітом ('0') має дати frame_err = '1'
    cnt_before := man_cnt;
    send_frame(rx_man, x"81", '0');
    wait for 4 * CLK_PERIOD;
    assert man_cnt = cnt_before + 1 and man_ferr_lst = '1'
      report "TEST3: frame error not detected" severity failure;
    report "TEST3: frame error detected OK";

    report "ALL TESTS PASSED" severity note;
    finished <= true;
    wait;
  end process;

end architecture sim;
