--------------------------------------------------------------------------------
-- Файл       : uart_rx.vhd
-- Проєкт     : Лабораторна робота №III, варіант 25 (UART, VHDL-2008)
-- Автор      : Турак Микола Ігорович, КІ-409
-- Ціль       : Intel Cyclone IV E EP4CE10F17C8
--
-- Опис:
--   Приймач UART формату 8N1. Вхід rx асинхронний щодо clk, тому спочатку
--   проходить через синхронізатор на 2 тригери. Після спадного фронту
--   (початок старт-біта) приймач чекає половину біта і перевіряє, що лінія
--   все ще '0' (захист від завад). Далі кожні CLKS_PER_BIT тактів робиться
--   вибірка в середині чергового біта. У середині стоп-біта перевіряється,
--   що лінія '1'; інакше фіксується помилка кадру.
--
-- Скидання:
--   Синхронне, активний рівень '1' (обґрунтування в uart_tx.vhd і docs/fsm.md).
--
-- FSM: IDLE -> START -> DATA -> STOP -> IDLE (див. docs/fsm.md)
--------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity uart_rx is
  generic (
    CLK_FREQ  : positive := 50_000_000;  -- тактова частота clk, Гц
    BAUD_RATE : positive := 115_200      -- швидкість прийому, бод
  );
  port (
    clk            : in  std_logic;                     -- системний такт (50 МГц)
    rst            : in  std_logic;                     -- синхронне скидання, активний '1'
    rx             : in  std_logic;                     -- послідовний вхід UART (асинхронний)
    rx_data        : out std_logic_vector(7 downto 0);  -- останній коректно прийнятий байт
    rx_valid       : out std_logic;                     -- імпульс 1 такт: прийнято коректний байт
    rx_frame_error : out std_logic                      -- імпульс 1 такт: стоп-біт = '0'
  );
end entity uart_rx;

architecture rtl of uart_rx is

  -- Дільник частоти: кількість тактів clk на один біт UART (434 для 50 МГц / 115200).
  constant CLKS_PER_BIT : positive := (CLK_FREQ + BAUD_RATE / 2) / BAUD_RATE;
  -- Кількість тактів від спадного фронту старт-біта до його середини.
  constant HALF_BIT     : natural  := (CLKS_PER_BIT - 1) / 2;

  -- Стани FSM приймача:
  --   IDLE  - очікування спадного фронту (початку старт-біта);
  --   START - відлік половини біта і перевірка старт-біта в його середині;
  --   DATA  - вибірка 8 біт даних у середині кожного біта;
  --   STOP  - перевірка стоп-біта і видача результату.
  type state_t is (IDLE, START, DATA, STOP);
  signal state : state_t := IDLE;

  -- Синхронізатор на 2 тригери. Обидва скидаються в '1' (стан спокою лінії),
  -- щоб після скидання не було хибного старт-біта.
  --   rx_meta - перший тригер, може бути метастабільним;
  --   rx_sync - другий тригер, стабільна копія rx для решти логіки.
  signal rx_meta : std_logic := '1';
  signal rx_sync : std_logic := '1';

  -- Лічильник тактів у межах біта: 0 .. CLKS_PER_BIT-1.
  signal clk_cnt   : natural range 0 to CLKS_PER_BIT - 1 := 0;
  -- Номер поточного біта даних: 0 .. 7.
  signal bit_idx   : natural range 0 to 7 := 0;
  -- Зсувний регістр: новий біт записується в розряд 7 і зсувається праворуч,
  -- після 8 біт перший прийнятий біт (D0) опиняється в розряді 0 (LSB first).
  signal shift_reg : std_logic_vector(7 downto 0) := (others => '0');
  -- Вихідні регістри.
  signal data_reg  : std_logic_vector(7 downto 0) := (others => '0');
  signal valid_reg : std_logic := '0';
  signal ferr_reg  : std_logic := '0';

begin

  ------------------------------------------------------------------------------
  -- Синхронізатор вхідного сигналу на 2 тригери.
  ------------------------------------------------------------------------------
  sync : process (clk)
  begin
    if rising_edge(clk) then
      if rst = '1' then
        rx_meta <= '1';
        rx_sync <= '1';
      else
        rx_meta <= rx;
        rx_sync <= rx_meta;
      end if;
    end if;
  end process sync;

  ------------------------------------------------------------------------------
  -- Основний процес: FSM, лічильник тактів, вибірка бітів.
  ------------------------------------------------------------------------------
  rx_fsm : process (clk)
  begin
    if rising_edge(clk) then
      if rst = '1' then
        state     <= IDLE;
        clk_cnt   <= 0;
        bit_idx   <= 0;
        shift_reg <= (others => '0');
        data_reg  <= (others => '0');
        valid_reg <= '0';
        ferr_reg  <= '0';
      else
        valid_reg <= '0';               -- імпульси за замовчуванням зняті
        ferr_reg  <= '0';

        case state is

          -- Очікування початку старт-біта (лінія перейшла в '0').
          when IDLE =>
            clk_cnt <= 0;
            bit_idx <= 0;
            if rx_sync = '0' then
              state <= START;
            end if;

          -- Відлік до середини старт-біта і його перевірка.
          when START =>
            if clk_cnt = HALF_BIT then
              clk_cnt <= 0;
              if rx_sync = '0' then
                state <= DATA;          -- старт підтверджено, далі вибірка кожні CLKS_PER_BIT
              else
                state <= IDLE;          -- короткий імпульс завади, хибний старт
              end if;
            else
              clk_cnt <= clk_cnt + 1;
            end if;

          -- Вибірка 8 біт даних, кожна в середині біта.
          when DATA =>
            if clk_cnt = CLKS_PER_BIT - 1 then
              clk_cnt   <= 0;
              shift_reg <= rx_sync & shift_reg(7 downto 1);
              if bit_idx = 7 then
                state <= STOP;
              else
                bit_idx <= bit_idx + 1;
              end if;
            else
              clk_cnt <= clk_cnt + 1;
            end if;

          -- Перевірка стоп-біта в його середині. Повернення в IDLE одразу,
          -- щоб встигнути побачити старт-біт наступного кадру.
          when STOP =>
            if clk_cnt = CLKS_PER_BIT - 1 then
              clk_cnt <= 0;
              if rx_sync = '1' then
                data_reg  <= shift_reg; -- коректний кадр
                valid_reg <= '1';
              else
                ferr_reg  <= '1';       -- стоп-біт '0': помилка кадру
              end if;
              state <= IDLE;
            else
              clk_cnt <= clk_cnt + 1;
            end if;

        end case;
      end if;
    end if;
  end process rx_fsm;

  ------------------------------------------------------------------------------
  -- Вихідні сигнали.
  ------------------------------------------------------------------------------
  rx_data        <= data_reg;
  rx_valid       <= valid_reg;
  rx_frame_error <= ferr_reg;

end architecture rtl;
