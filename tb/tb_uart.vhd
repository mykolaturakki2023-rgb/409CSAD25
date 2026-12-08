--------------------------------------------------------------------------------
-- Файл       : tb_uart.vhd
-- Проєкт     : Лабораторна робота №III, варіант 25 (UART, VHDL-2008)
-- Автор      : Турак Микола Ігорович, КІ-409
--
-- Опис:
--   Самоперевірний testbench для uart_top (uart_tx + uart_rx).
--
--   Тест 1. Loopback: байти 0x55, 0xA3, 0x00, 0xFF подаються на передавач,
--           лінія tx з'єднана з rx. Перевіряється:
--             а) монітор лінії tx незалежно декодує кадр (старт-біт, 8 біт
--                LSB first, стоп-біт) і порівнює з очікуваним байтом;
--             б) приймач видає rx_valid з тим самим байтом.
--   Тест 2. Зовнішній пристрій: процедура uart_send побітово формує кадр
--           безпосередньо на вході rx з ідеальним бод-рейтом 115200
--           (1 с / 115200 = 8,6806 мкс), тобто приймач перевіряється
--           незалежно від передавача.
--   Тест 3. Помилка кадру: кадр зі стоп-бітом '0' має дати rx_frame_error
--           і не має дати rx_valid.
--   Тест 4. Завада: короткий імпульс '0' (1 мкс) на rx не має сприйматися
--           як старт-біт.
--
--   Для кожного байта виводиться "PASS" або "FAIL", наприкінці
--   "ALL TESTS PASSED" або повідомлення з кількістю помилок (severity failure,
--   тому GHDL повертає ненульовий код). Симуляція завершується std.env.finish.
--------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_uart is
end entity tb_uart;

architecture sim of tb_uart is

  ------------------------------------------------------------------------------
  -- Параметри
  ------------------------------------------------------------------------------
  constant CLK_FREQ     : positive := 50_000_000;
  constant BAUD_RATE    : positive := 115_200;
  constant CLK_PERIOD   : time     := 1 sec / CLK_FREQ;              -- 20 нс
  -- Тривалість біта передавача DUT (ціле число тактів, 434 × 20 нс = 8,68 мкс)
  constant CLKS_PER_BIT : positive := (CLK_FREQ + BAUD_RATE / 2) / BAUD_RATE;
  constant DUT_BIT      : time     := CLKS_PER_BIT * CLK_PERIOD;
  -- Ідеальна тривалість біта зовнішнього пристрою (8,6806 мкс)
  constant EXT_BIT      : time     := 1 sec / BAUD_RATE;
  -- Тайм-аут очікування одного кадру (з запасом у 2 кадри)
  constant FRAME_TIMEOUT : time    := 20 * DUT_BIT;

  type byte_array_t is array (natural range <>) of std_logic_vector(7 downto 0);
  constant TEST_BYTES : byte_array_t := (x"55", x"A3", x"00", x"FF");

  ------------------------------------------------------------------------------
  -- Сигнали DUT
  ------------------------------------------------------------------------------
  signal clk            : std_logic := '0';
  signal rst            : std_logic := '1';
  signal tx_start       : std_logic := '0';
  signal tx_data        : std_logic_vector(7 downto 0) := (others => '0');
  signal tx             : std_logic;
  signal tx_busy        : std_logic;
  signal tx_done        : std_logic;
  signal rx             : std_logic;
  signal rx_data        : std_logic_vector(7 downto 0);
  signal rx_valid       : std_logic;
  signal rx_frame_error : std_logic;

  ------------------------------------------------------------------------------
  -- Сигнали оточення
  ------------------------------------------------------------------------------
  signal sim_done    : boolean   := false;  -- зупиняє генератор такту
  signal loopback_en : std_logic := '1';    -- '1': rx <= tx, '0': rx <= ext_rx
  signal ext_rx      : std_logic := '1';    -- лінія "іншого пристрою"

  -- Лічильники подій приймача (єдиний драйвер - процес rx_capture)
  signal rx_count    : natural := 0;
  signal ferr_count  : natural := 0;
  signal rx_last     : std_logic_vector(7 downto 0) := (others => '0');

  -- Результати монітора лінії tx (єдиний драйвер - процес tx_monitor)
  signal txmon_errors : natural := 0;
  signal txmon_done   : boolean := false;

  ------------------------------------------------------------------------------
  -- Процедура "іншого пристрою": побітово формує кадр 8N1 на лінії.
  --   line     - лінія, на яку видається кадр;
  --   data     - байт;
  --   bit_time - тривалість біта;
  --   stop_bit - значення стоп-біта ('1' - коректний кадр, '0' - помилка кадру).
  ------------------------------------------------------------------------------
  procedure uart_send (
    signal   line     : out std_logic;
    constant data     : in  std_logic_vector(7 downto 0);
    constant bit_time : in  time;
    constant stop_bit : in  std_logic := '1'
  ) is
  begin
    line <= '0';                        -- старт-біт
    wait for bit_time;
    for i in 0 to 7 loop                -- дані, LSB first
      line <= data(i);
      wait for bit_time;
    end loop;
    line <= stop_bit;                   -- стоп-біт
    wait for bit_time;
    line <= '1';                        -- стан спокою
  end procedure uart_send;

begin

  ------------------------------------------------------------------------------
  -- Тестований модуль
  ------------------------------------------------------------------------------
  dut : entity work.uart_top
    generic map (
      CLK_FREQ  => CLK_FREQ,
      BAUD_RATE => BAUD_RATE
    )
    port map (
      clk            => clk,
      rst            => rst,
      tx_start       => tx_start,
      tx_data        => tx_data,
      tx             => tx,
      tx_busy        => tx_busy,
      tx_done        => tx_done,
      rx             => rx,
      rx_data        => rx_data,
      rx_valid       => rx_valid,
      rx_frame_error => rx_frame_error
    );

  -- Мультиплексор входу приймача: loopback або зовнішній пристрій.
  rx <= tx when loopback_en = '1' else ext_rx;

  ------------------------------------------------------------------------------
  -- Генератор такту 50 МГц
  ------------------------------------------------------------------------------
  clk_gen : process
  begin
    while not sim_done loop
      clk <= '0';
      wait for CLK_PERIOD / 2;
      clk <= '1';
      wait for CLK_PERIOD / 2;
    end loop;
    wait;
  end process clk_gen;

  ------------------------------------------------------------------------------
  -- Фіксація подій приймача: кожен імпульс rx_valid / rx_frame_error
  -- збільшує відповідний лічильник.
  ------------------------------------------------------------------------------
  rx_capture : process (clk)
  begin
    if rising_edge(clk) then
      if rx_valid = '1' then
        rx_last  <= rx_data;
        rx_count <= rx_count + 1;
      end if;
      if rx_frame_error = '1' then
        ferr_count <= ferr_count + 1;
      end if;
    end if;
  end process rx_capture;

  ------------------------------------------------------------------------------
  -- Монітор лінії tx: незалежно від приймача DUT декодує кадри передавача
  -- у тесті 1 і перевіряє старт-біт, біти даних і стоп-біт.
  ------------------------------------------------------------------------------
  tx_monitor : process
    variable bits   : std_logic_vector(7 downto 0);
    variable errors : natural := 0;
    variable ok     : boolean;
  begin
    wait until rst = '0';
    for n in TEST_BYTES'range loop
      wait until tx = '0';              -- спадний фронт: початок старт-біта
      wait for DUT_BIT / 2;             -- середина старт-біта
      ok := (tx = '0');
      for i in 0 to 7 loop
        wait for DUT_BIT;
        bits(i) := tx;
      end loop;
      wait for DUT_BIT;                 -- середина стоп-біта
      ok := ok and (tx = '1') and (bits = TEST_BYTES(n));
      if ok then
        report "PASS: tx line frame " & integer'image(n) &
               " = 0x" & to_hstring(bits);
      else
        errors := errors + 1;
        report "FAIL: tx line frame " & integer'image(n) &
               " = 0x" & to_hstring(bits) &
               ", expected 0x" & to_hstring(TEST_BYTES(n))
          severity error;
      end if;
    end loop;
    txmon_errors <= errors;
    txmon_done   <= true;
    wait;
  end process tx_monitor;

  ------------------------------------------------------------------------------
  -- Основний процес: скидання, тести 1-4, підсумок.
  ------------------------------------------------------------------------------
  stimulus : process
    variable errors   : natural := 0;
    variable cnt_prev : natural;

    -- Перевірка прийнятого байта: чекає нового rx_valid не довше тайм-ауту.
    procedure check_rx (constant name : in string;
                        constant exp  : in std_logic_vector(7 downto 0)) is
    begin
      if rx_count = cnt_prev then
        wait until rx_count /= cnt_prev for FRAME_TIMEOUT;
      end if;
      if rx_count = cnt_prev then
        errors := errors + 1;
        report "FAIL: " & name & " 0x" & to_hstring(exp) & ": no rx_valid (timeout)"
          severity error;
      elsif rx_last = exp then
        report "PASS: " & name & " 0x" & to_hstring(exp);
      else
        errors := errors + 1;
        report "FAIL: " & name & " expected 0x" & to_hstring(exp) &
               ", got 0x" & to_hstring(rx_last)
          severity error;
      end if;
      cnt_prev := rx_count;
    end procedure check_rx;

  begin
    -- Скидання: 10 тактів, зняття синхронно зі спадом clk.
    rst <= '1';
    wait for 10 * CLK_PERIOD;
    wait until falling_edge(clk);
    rst <= '0';
    wait for 10 * CLK_PERIOD;
    cnt_prev := rx_count;

    ----------------------------------------------------------------------------
    report "=== Test 1: loopback tx -> rx ===";
    loopback_en <= '1';
    for n in TEST_BYTES'range loop
      wait until falling_edge(clk);
      tx_data  <= TEST_BYTES(n);
      tx_start <= '1';
      wait until falling_edge(clk);
      tx_start <= '0';
      tx_data  <= x"00";                -- змінюємо вхід: байт уже зафіксовано
      check_rx("loopback", TEST_BYTES(n));
      if tx_busy = '1' then
        wait until tx_busy = '0';       -- дочекатися кінця стоп-біта
      end if;
    end loop;
    if not txmon_done then
      wait until txmon_done;
    end if;
    errors := errors + txmon_errors;

    ----------------------------------------------------------------------------
    report "=== Test 2: external device -> rx (115200 baud) ===";
    wait for 2 * DUT_BIT;
    loopback_en <= '0';
    wait for 2 * DUT_BIT;
    for n in TEST_BYTES'range loop
      uart_send(ext_rx, TEST_BYTES(n), EXT_BIT);
      check_rx("external", TEST_BYTES(n));
    end loop;
    -- Кадри "впритул", без паузи між стоп-бітом і наступним старт-бітом.
    uart_send(ext_rx, x"3C", EXT_BIT);
    check_rx("external back-to-back", x"3C");
    uart_send(ext_rx, x"C3", EXT_BIT);
    check_rx("external back-to-back", x"C3");

    ----------------------------------------------------------------------------
    report "=== Test 3: frame error (stop bit = '0') ===";
    wait for 2 * EXT_BIT;
    cnt_prev := rx_count;
    uart_send(ext_rx, x"A5", EXT_BIT, stop_bit => '0');
    wait for 2 * EXT_BIT;
    if ferr_count = 1 and rx_count = cnt_prev then
      report "PASS: frame error detected, no rx_valid";
    else
      errors := errors + 1;
      report "FAIL: frame error: ferr_count = " & integer'image(ferr_count) &
             ", new rx_valid = " & integer'image(rx_count - cnt_prev)
        severity error;
    end if;

    ----------------------------------------------------------------------------
    report "=== Test 4: glitch on rx is not a start bit ===";
    ext_rx <= '0';
    wait for 1 us;                      -- імпульс коротший за пів біта
    ext_rx <= '1';
    wait for 12 * EXT_BIT;
    if rx_count = cnt_prev and ferr_count = 1 then
      report "PASS: glitch ignored";
    else
      errors := errors + 1;
      report "FAIL: glitch produced rx event" severity error;
    end if;
    -- Після завади приймач має нормально прийняти наступний байт.
    uart_send(ext_rx, x"5A", EXT_BIT);
    check_rx("after glitch", x"5A");

    ----------------------------------------------------------------------------
    wait for 5 * CLK_PERIOD;
    if errors = 0 then
      report "ALL TESTS PASSED";
    else
      report "TESTS FAILED: " & integer'image(errors) & " error(s)"
        severity failure;
    end if;
    sim_done <= true;
    std.env.finish;
  end process stimulus;

end architecture sim;
