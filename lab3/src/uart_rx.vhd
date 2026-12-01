--------------------------------------------------------------------------------
-- Модуль:  uart_rx
-- Опис:    Приймач UART, формат 8N1. Вхідний сигнал rx асинхронний, тому
--          проходить через дворівневий синхронізатор. Початок кадру
--          визначається за спадним фронтом, біти читаються в середині
--          бітового інтервалу.
-- Generic: CLKS_PER_BIT - кількість тактів clk на один біт.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity uart_rx is
  generic (
    CLKS_PER_BIT : positive := 434
  );
  port (
    clk        : in  std_logic;                     -- системний такт
    rst        : in  std_logic;                     -- синхронне скидання (активний '1')
    rx         : in  std_logic;                     -- лінія RxD (асинхронний вхід)
    data_out   : out std_logic_vector(7 downto 0);  -- прийнятий байт
    data_valid : out std_logic;                     -- імпульс в 1 такт: data_out містить новий байт
    frame_err  : out std_logic                      -- '1', якщо стоп-біт не дорівнює '1' (діє разом з data_valid)
  );
end entity uart_rx;

architecture rtl of uart_rx is

  -- Стани FSM приймача
  type state_t is (IDLE, START_BIT, DATA_BITS, STOP_BIT);
  signal state   : state_t := IDLE;

  signal rx_s1, rx_s2 : std_logic := '1';           -- синхронізатор вхідного сигналу
  signal rx_prev      : std_logic := '1';           -- попереднє значення для виявлення фронту
  signal clk_cnt      : integer range 0 to CLKS_PER_BIT - 1 := 0;
  signal bit_idx      : integer range 0 to 7 := 0;
  signal shreg        : std_logic_vector(7 downto 0) := (others => '0'); -- зсувний регістр приймання
  signal data_out_i   : std_logic_vector(7 downto 0) := (others => '0');
  signal valid_i      : std_logic := '0';
  signal ferr_i       : std_logic := '0';

begin

  data_out   <= data_out_i;
  data_valid <= valid_i;
  frame_err  <= ferr_i;

  process (clk)
  begin
    if rising_edge(clk) then
      -- Синхронізація асинхронного входу (захист від метастабільності)
      rx_s1   <= rx;
      rx_s2   <= rx_s1;
      rx_prev <= rx_s2;
      valid_i <= '0';                            -- data_valid - одноразовий імпульс

      if rst = '1' then
        state   <= IDLE;
        clk_cnt <= 0;
        bit_idx <= 0;
        ferr_i  <= '0';
      else
        case state is

          -- Очікування спадного фронту (початок стартового біта)
          when IDLE =>
            clk_cnt <= 0;
            bit_idx <= 0;
            if rx_prev = '1' and rx_s2 = '0' then
              state <= START_BIT;
            end if;

          -- Чекаємо половину біта й перевіряємо, що старт справжній, а не завада
          when START_BIT =>
            if clk_cnt = (CLKS_PER_BIT - 1) / 2 then
              clk_cnt <= 0;
              if rx_s2 = '0' then
                state <= DATA_BITS;
              else
                state <= IDLE;                   -- хибний старт
              end if;
            else
              clk_cnt <= clk_cnt + 1;
            end if;

          -- Кожні CLKS_PER_BIT тактів (середина біта) записуємо біт, LSB first
          when DATA_BITS =>
            if clk_cnt = CLKS_PER_BIT - 1 then
              clk_cnt        <= 0;
              shreg(bit_idx) <= rx_s2;
              if bit_idx = 7 then
                bit_idx <= 0;
                state   <= STOP_BIT;
              else
                bit_idx <= bit_idx + 1;
              end if;
            else
              clk_cnt <= clk_cnt + 1;
            end if;

          -- Середина стоп-біта: видаємо байт і перевіряємо рівень '1'
          when STOP_BIT =>
            if clk_cnt = CLKS_PER_BIT - 1 then
              clk_cnt    <= 0;
              data_out_i <= shreg;
              ferr_i     <= not rx_s2;
              valid_i    <= '1';
              state      <= IDLE;
            else
              clk_cnt <= clk_cnt + 1;
            end if;

        end case;
      end if;
    end if;
  end process;

end architecture rtl;
