# 409CSAD25 — Лабораторна робота №I

**Проєктування AI-агента для автоматизації розробки та CI/CD**

| Поле | Значення |
|------|----------|
| ПІБ | Турак Микола Ігорович |
| Група | КІ-409 |
| Номер у списку | 25 |
| Варіант | 1 — C++ / CMake / GoogleTest + CTest |
| AI-середовище | GitHub Copilot (VS Code, Chat в режимі Agent) |

## Опис

Репозиторій містить AI-агента **build-engineer** для GitHub Copilot. Агент
відтворює з нуля кросплатформний C++-проєкт Hello World:

- виконуваний файл `hello`;
- бібліотечну функцію `add()` і юніт-тест `BasicAddition` (GoogleTest, запуск через CTest);
- скрипти складання `ci.sh` (Linux/macOS) і `ci.bat` (Windows);
- GitHub Actions workflow `ci.yml` з matrix для `ubuntu-latest`, `windows-latest`, `macos-latest`.

Агент складається з manifest (`.github/agents/build-engineer.agent.md`), skills
(`.github/skills/*/SKILL.md`), commands (`.github/prompts/*.prompt.md`) і
оркестратора `init`.

## Гілки

- `develop`: лише агент з інструкціями. Запуск `/init` відтворює вміст гілки feature.
- `feature/lab1-agent`: повний проєкт: агент, сорси, тести, CI, документація.

## Як запустити агента

1. Відкрити репозиторій у VS Code з активним GitHub Copilot.
2. Відкрити Copilot Chat і у списку агентів вибрати **build-engineer**.
3. Ввести в чаті `/init`. Окремі кроки запускаються командами
   `/git-init`, `/create-project`, `/create-build`, `/create-actions`, `/check`.

Точні команди запуску агента і локальної перевірки наведено в [docs/usage.md](docs/usage.md),
архітектуру агента описано в [docs/architecture.md](docs/architecture.md).

---

# Лабораторна робота №III: UART на ПЛІС

**Розробка та верифікація послідовних комунікаційних протоколів на ПЛІС**

| Поле | Значення |
|------|----------|
| Варіант | 25: UART, VHDL-2008 |
| ПЛІС | Intel Cyclone IV E EP4CE10F17C8 |
| Параметри | `CLK_FREQ = 50 MHz`, `BAUD_RATE = 115200` (generic), кадр 8N1 |
| Скидання | синхронне, активний рівень `'1'` (обґрунтування в [docs/fsm.md](docs/fsm.md)) |
| Інструменти | GHDL 5.1 + GTKWave (симуляція), Quartus Prime Lite 23.1std (синтез) |
| Гілка | `feature/develop/3-uart` |

`CLKS_PER_BIT` не задано числом у коді, його обчислено з generic-ів:
`(CLK_FREQ + BAUD_RATE/2) / BAUD_RATE = 434`, тобто 115 207 бод, похибка +0.006 %.

## Структура

| Шлях | Вміст |
|------|-------|
| [src/uart_tx.vhd](src/uart_tx.vhd) | передавач 8N1, FSM IDLE → START → DATA → STOP |
| [src/uart_rx.vhd](src/uart_rx.vhd) | приймач: 2-FF синхронізатор, відлік у середині біта, захист від хибного старту, `rx_frame_error` |
| [src/uart_top.vhd](src/uart_top.vhd) | top-level: передавач і приймач з одним тактом і скиданням |
| [tb/tb_uart.vhd](tb/tb_uart.vhd) | self-checking testbench, 4 тести, 18 перевірок |
| [sim/run_sim.bat](sim/run_sim.bat), [sim/run_sim.sh](sim/run_sim.sh) | компіляція та запуск симуляції в GHDL |
| [sim/uart.gtkw](sim/uart.gtkw) | збережений набір сигналів для GTKWave |
| [syn/uart_project.tcl](syn/uart_project.tcl) | створення проєкту Quartus |
| [syn/uart_top.sdc](syn/uart_top.sdc) | часові обмеження: такт 50 MHz |
| [docs/fsm.md](docs/fsm.md) | діаграми станів Tx/Rx і опис логіки приймача |
| [docs/results.md](docs/results.md) | ресурси, Fmax, порівняння з вимогами |

## Симуляція (GHDL + GTKWave)

Потрібні `ghdl` (≥ 4.0, з підтримкою `--std=08`) і `gtkwave` у PATH. Команди запускати з кореня репозиторію.

Windows (cmd / PowerShell):

```bat
sim\run_sim.bat
gtkwave sim\uart.ghw sim\uart.gtkw
```

Linux / macOS / Git Bash:

```sh
sh sim/run_sim.sh
gtkwave sim/uart.ghw sim/uart.gtkw
```

Обидва скрипти виконують такі команди:

```sh
ghdl -a --std=08 --workdir=sim/work src/uart_tx.vhd src/uart_rx.vhd src/uart_top.vhd tb/tb_uart.vhd
ghdl -e --std=08 --workdir=sim/work tb_uart
ghdl -r --std=08 --workdir=sim/work tb_uart --wave=sim/uart.ghw
```

Testbench перевіряє результат сам:
- якщо всі тести пройшли, в кінці виводу буде `ALL TESTS PASSED`, а код виходу дорівнюватиме 0;
- якщо щось не так, буде `TESTS FAILED: N error(s)` і ненульовий код виходу.

Тести:
1. Loopback `tx → rx`: байти 0x55, 0xA3, 0x00, 0xFF.
2. Зовнішній пристрій на лінії `rx`: ті самі байти та два кадри підряд (0x3C, 0xC3).
3. Помилка кадру: стоп-біт `'0'` має дати `rx_frame_error`.
4. Глітч 1 мкс на лінії `rx` має бути відкинутий, після нього байт 0x5A приймається правильно.

## Синтез і часовий аналіз (Quartus Prime Lite)

Потрібен `quartus_sh` у PATH, тобто папка `<каталог Quartus>\quartus\bin64`. Команди запускати з кореня репозиторію:

```sh
quartus_sh -t syn/uart_project.tcl
cd syn
quartus_sh --flow compile uart_top
quartus_sta uart_top
```

Якщо папки Quartus немає в PATH, команди можна запускати за повним шляхом, наприклад
`D:\polytech\intelFPGALite\quartus\bin64\quartus_sh.exe`.

Звіти лежать у `syn/output_files/`:
- `uart_top.fit.summary` — ресурси;
- `uart_top.sta.rpt` — Fmax і slack.

Підсумок ([docs/results.md](docs/results.md)):

| Показник | Значення |
|----------|----------|
| Total logic elements | 118 / 10 320 (1 %) |
| Total registers | 62 |
| Fmax (Slow 1200mV 85C) | 188.64 MHz (вимога 50 MHz, запас ×3.77) |
| Швидкість UART | 115 207 бод (вимога 115 200, похибка +0.006 %) |
