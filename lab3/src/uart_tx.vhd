--------------------------------------------------------------------------------
-- Модуль:  uart_tx
-- Опис:    Передавач UART, формат 8N1 (8 біт даних, без паритету, 1 стоп-біт).
--          Біти передаються починаючи з молодшого (LSB first).
-- Generic: CLKS_PER_BIT - кількість тактів clk на один біт
--          (= F_clk / baud, напр. 50 000 000 / 115 200 = 434).
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity uart_tx is
  generic (
    CLKS_PER_BIT : positive := 434
  );
  port (
    clk     : in  std_logic;                     -- системний такт
    rst     : in  std_logic;                     -- синхронне скидання (активний '1')
    start   : in  std_logic;                     -- імпульс запуску передачі (приймається, коли busy = '0')
    data_in : in  std_logic_vector(7 downto 0);  -- байт для передачі
    tx      : out std_logic;                     -- лінія TxD (в спокої = '1')
    busy    : out std_logic;                     -- '1' поки йде передача кадру
    done    : out std_logic                      -- імпульс в 1 такт по завершенні кадру
  );
end entity uart_tx;

architecture rtl of uart_tx is

  -- Стани скінченного автомата (FSM) передавача
  type state_t is (IDLE, START_BIT, DATA_BITS, STOP_BIT);
  signal state   : state_t := IDLE;

  signal clk_cnt : integer range 0 to CLKS_PER_BIT - 1 := 0;  -- лічильник тактів у межах біта
  signal bit_idx : integer range 0 to 7 := 0;                 -- номер біта даних, що передається
  signal shreg   : std_logic_vector(7 downto 0) := (others => '0'); -- копія байта, що передається
  signal tx_reg  : std_logic := '1';                          -- вихідний регістр лінії TxD
  signal busy_i  : std_logic := '0';
  signal done_i  : std_logic := '0';

begin

  tx   <= tx_reg;
  busy <= busy_i;
  done <= done_i;

  process (clk)
  begin
    if rising_edge(clk) then
      done_i <= '0';                             -- done - одноразовий імпульс

      if rst = '1' then
        state   <= IDLE;
        clk_cnt <= 0;
        bit_idx <= 0;
        tx_reg  <= '1';
        busy_i  <= '0';
      else
        case state is

          -- Очікування запиту на передачу, лінія в стані "1"
          when IDLE =>
            tx_reg  <= '1';
            clk_cnt <= 0;
            bit_idx <= 0;
            if start = '1' then
              shreg  <= data_in;                 -- фіксуємо байт
              busy_i <= '1';
              state  <= START_BIT;
            end if;

          -- Стартовий біт: лінія = '0' протягом CLKS_PER_BIT тактів
          when START_BIT =>
            tx_reg <= '0';
            if clk_cnt = CLKS_PER_BIT - 1 then
              clk_cnt <= 0;
              state   <= DATA_BITS;
            else
              clk_cnt <= clk_cnt + 1;
            end if;

          -- 8 бітів даних, молодший біт першим
          when DATA_BITS =>
            tx_reg <= shreg(bit_idx);
            if clk_cnt = CLKS_PER_BIT - 1 then
              clk_cnt <= 0;
              if bit_idx = 7 then
                bit_idx <= 0;
                state   <= STOP_BIT;
              else
                bit_idx <= bit_idx + 1;
              end if;
            else
              clk_cnt <= clk_cnt + 1;
            end if;

          -- Стоп-біт: лінія = '1', після нього кадр завершено
          when STOP_BIT =>
            tx_reg <= '1';
            if clk_cnt = CLKS_PER_BIT - 1 then
              clk_cnt <= 0;
              done_i  <= '1';
              busy_i  <= '0';
              state   <= IDLE;
            else
              clk_cnt <= clk_cnt + 1;
            end if;

        end case;
      end if;
    end if;
  end process;

end architecture rtl;
