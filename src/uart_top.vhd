--------------------------------------------------------------------------------
-- Файл       : uart_top.vhd
-- Проєкт     : Лабораторна робота №III, варіант 25 (UART, VHDL-2008)
-- Автор      : Турак Микола Ігорович, КІ-409
-- Ціль       : Intel Cyclone IV E EP4CE10F17C8
--
-- Опис:
--   Верхній модуль для синтезу: об'єднує незалежні передавач (uart_tx) і
--   приймач (uart_rx) зі спільним тактом і скиданням. Передавач і приймач
--   працюють одночасно (повний дуплекс). Для перевірки на платі вихід tx
--   можна з'єднати зовнішньою перемичкою з входом rx (loopback).
--------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;

entity uart_top is
  generic (
    CLK_FREQ  : positive := 50_000_000;  -- тактова частота clk, Гц
    BAUD_RATE : positive := 115_200      -- швидкість UART, бод
  );
  port (
    clk            : in  std_logic;                     -- системний такт 50 МГц
    rst            : in  std_logic;                     -- синхронне скидання, активний '1'
    -- Інтерфейс передавача
    tx_start       : in  std_logic;                     -- запуск передачі байта
    tx_data        : in  std_logic_vector(7 downto 0);  -- байт для передачі
    tx             : out std_logic;                     -- послідовний вихід UART
    tx_busy        : out std_logic;                     -- передавач зайнятий
    tx_done        : out std_logic;                     -- передачу завершено (1 такт)
    -- Інтерфейс приймача
    rx             : in  std_logic;                     -- послідовний вхід UART
    rx_data        : out std_logic_vector(7 downto 0);  -- прийнятий байт
    rx_valid       : out std_logic;                     -- байт прийнято (1 такт)
    rx_frame_error : out std_logic                      -- помилка стоп-біта (1 такт)
  );
end entity uart_top;

architecture rtl of uart_top is
begin

  -- Передавач UART.
  u_tx : entity work.uart_tx
    generic map (
      CLK_FREQ  => CLK_FREQ,
      BAUD_RATE => BAUD_RATE
    )
    port map (
      clk      => clk,
      rst      => rst,
      tx_start => tx_start,
      tx_data  => tx_data,
      tx       => tx,
      tx_busy  => tx_busy,
      tx_done  => tx_done
    );

  -- Приймач UART.
  u_rx : entity work.uart_rx
    generic map (
      CLK_FREQ  => CLK_FREQ,
      BAUD_RATE => BAUD_RATE
    )
    port map (
      clk            => clk,
      rst            => rst,
      rx             => rx,
      rx_data        => rx_data,
      rx_valid       => rx_valid,
      rx_frame_error => rx_frame_error
    );

end architecture rtl;
