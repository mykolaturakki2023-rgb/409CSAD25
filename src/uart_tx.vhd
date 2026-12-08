--------------------------------------------------------------------------------
-- Файл       : uart_tx.vhd
-- Проєкт     : Лабораторна робота №III, варіант 25 (UART, VHDL-2008)
-- Автор      : Турак Микола Ігорович, КІ-409
-- Ціль       : Intel Cyclone IV E EP4CE10F17C8
--
-- Опис:
--   Передавач UART формату 8N1: 1 старт-біт ('0'), 8 біт даних молодшим
--   бітом уперед (LSB first), без біта парності, 1 стоп-біт ('1').
--   Тривалість одного біта задається дільником тактової частоти
--   CLKS_PER_BIT, який обчислюється з generic CLK_FREQ і BAUD_RATE.
--
-- Скидання:
--   Синхронне, активний рівень '1'. Увесь проєкт працює в одному тактовому
--   домені clk, тому синхронне скидання не має проблем із метастабільністю
--   при знятті скидання. У логічних елементах Cyclone IV є вхід синхронного
--   очищення (SCLR), тому таке скидання не потребує додаткових LUT.
--
-- FSM: IDLE -> START -> DATA -> STOP -> IDLE (див. docs/fsm.md)
--------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity uart_tx is
  generic (
    CLK_FREQ  : positive := 50_000_000;  -- тактова частота clk, Гц
    BAUD_RATE : positive := 115_200      -- швидкість передачі, бод
  );
  port (
    clk      : in  std_logic;                     -- системний такт (50 МГц)
    rst      : in  std_logic;                     -- синхронне скидання, активний '1'
    tx_start : in  std_logic;                     -- запуск передачі; приймається лише в IDLE
    tx_data  : in  std_logic_vector(7 downto 0);  -- байт для передачі, фіксується по tx_start
    tx       : out std_logic;                     -- послідовний вихід UART (у спокої '1')
    tx_busy  : out std_logic;                     -- '1', поки передається кадр
    tx_done  : out std_logic                      -- імпульс 1 такт після завершення стоп-біта
  );
end entity uart_tx;

architecture rtl of uart_tx is

  -- Дільник частоти: кількість тактів clk на один біт UART.
  -- Додавання BAUD_RATE/2 дає округлення до найближчого цілого
  -- (для 50 МГц / 115200 = 434,03 -> 434).
  constant CLKS_PER_BIT : positive := (CLK_FREQ + BAUD_RATE / 2) / BAUD_RATE;

  -- Стани FSM передавача:
  --   IDLE  - лінія в стані спокою ('1'), очікування tx_start;
  --   START - видача старт-біта ('0');
  --   DATA  - видача 8 біт даних, LSB first;
  --   STOP  - видача стоп-біта ('1').
  type state_t is (IDLE, START, DATA, STOP);
  signal state : state_t := IDLE;

  -- Лічильник тактів у межах одного біта: 0 .. CLKS_PER_BIT-1.
  signal clk_cnt  : natural range 0 to CLKS_PER_BIT - 1 := 0;
  -- Номер поточного біта даних: 0 .. 7.
  signal bit_idx  : natural range 0 to 7 := 0;
  -- Зсувний регістр: копія tx_data, зсувається праворуч після кожного біта,
  -- тому поточний біт для видачі завжди в розряді 0.
  signal shift_reg : std_logic_vector(7 downto 0) := (others => '0');
  -- Регістр вихідної лінії (вихід з тригера, без глітчів).
  signal tx_reg   : std_logic := '1';
  -- Регістр імпульсу завершення передачі.
  signal done_reg : std_logic := '0';

begin

  ------------------------------------------------------------------------------
  -- Основний процес: FSM, лічильник тактів біта, зсувний регістр.
  -- Усі виходи формуються регістрами, комбінаційних виходів немає.
  ------------------------------------------------------------------------------
  tx_fsm : process (clk)
  begin
    if rising_edge(clk) then
      if rst = '1' then
        state     <= IDLE;
        clk_cnt   <= 0;
        bit_idx   <= 0;
        shift_reg <= (others => '0');
        tx_reg    <= '1';               -- лінія в стані спокою
        done_reg  <= '0';
      else
        done_reg <= '0';                -- за замовчуванням імпульс знятий

        case state is

          -- Очікування команди на передачу.
          when IDLE =>
            tx_reg  <= '1';
            clk_cnt <= 0;
            bit_idx <= 0;
            if tx_start = '1' then
              shift_reg <= tx_data;     -- фіксуємо байт, tx_data далі можна змінювати
              tx_reg    <= '0';         -- одразу починаємо старт-біт
              state     <= START;
            end if;

          -- Старт-біт: лінія '0' протягом CLKS_PER_BIT тактів.
          when START =>
            if clk_cnt = CLKS_PER_BIT - 1 then
              clk_cnt <= 0;
              tx_reg  <= shift_reg(0);  -- перший біт даних (D0)
              state   <= DATA;
            else
              clk_cnt <= clk_cnt + 1;
            end if;

          -- Біти даних: кожен триває CLKS_PER_BIT тактів.
          when DATA =>
            if clk_cnt = CLKS_PER_BIT - 1 then
              clk_cnt <= 0;
              if bit_idx = 7 then
                tx_reg <= '1';          -- усі 8 біт видано, починаємо стоп-біт
                state  <= STOP;
              else
                bit_idx   <= bit_idx + 1;
                -- зсув праворуч: наступний біт переходить у розряд 0
                shift_reg <= '0' & shift_reg(7 downto 1);
                tx_reg    <= shift_reg(1);
              end if;
            else
              clk_cnt <= clk_cnt + 1;
            end if;

          -- Стоп-біт: лінія '1' протягом CLKS_PER_BIT тактів.
          when STOP =>
            if clk_cnt = CLKS_PER_BIT - 1 then
              clk_cnt  <= 0;
              done_reg <= '1';          -- кадр передано
              state    <= IDLE;
            else
              clk_cnt <= clk_cnt + 1;
            end if;

        end case;
      end if;
    end if;
  end process tx_fsm;

  ------------------------------------------------------------------------------
  -- Вихідні сигнали.
  ------------------------------------------------------------------------------
  tx      <= tx_reg;
  tx_busy <= '0' when state = IDLE else '1';  -- зайнятий у START, DATA, STOP
  tx_done <= done_reg;

end architecture rtl;
