--------------------------------------------------------------------------------
-- Модуль:  uart_top
-- Опис:    Верхній рівень: передавач і приймач UART на одному кристалі.
--          Використовується для синтезу та аналізу ресурсів / Fmax.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity uart_top is
    generic (
        CLKS_PER_BIT : positive := 434   -- 50 МГц / 115200 бод
    );
    port (
        clk          : in  std_logic;
        rst          : in  std_logic;
        -- Передавач
        tx_start     : in  std_logic;
        tx_data      : in  std_logic_vector(7 downto 0);
        tx_pin       : out std_logic;
        tx_busy      : out std_logic;
        tx_done      : out std_logic;
        -- Приймач
        rx_pin       : in  std_logic;
        rx_data      : out std_logic_vector(7 downto 0);
        rx_valid     : out std_logic;
        rx_frame_err : out std_logic
    );
end entity uart_top;

architecture rtl of uart_top is
begin

    u_tx : entity work.uart_tx
        generic map (CLKS_PER_BIT => CLKS_PER_BIT)
        port map (
            clk => clk, rst => rst, start => tx_start, data_in => tx_data,
            tx  => tx_pin, busy => tx_busy, done => tx_done
        );

    u_rx : entity work.uart_rx
        generic map (CLKS_PER_BIT => CLKS_PER_BIT)
        port map (
            clk => clk, rst => rst, rx => rx_pin, data_out => rx_data,
            data_valid => rx_valid, frame_err => rx_frame_err
        );

end architecture rtl;
