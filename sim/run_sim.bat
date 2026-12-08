@echo off
rem Компіляція і запуск симуляції UART у GHDL (VHDL-2008).
rem Результат: sim\uart.ghw (файл хвиль для GTKWave, зберігає назви станів FSM).
rem Запуск з будь-якої теки: sim\run_sim.bat
rem Відкрити хвилі:          gtkwave sim\uart.ghw sim\uart.gtkw
chcp 65001 >nul
setlocal
cd /d "%~dp0.."

set WORK=sim\work
if not exist %WORK% mkdir %WORK%
rem чиста бібліотека work при кожному запуску
if exist %WORK%\work-obj08.cf del /q %WORK%\work-obj08.cf
set GHDL_FLAGS=--std=08 --workdir=%WORK%

ghdl -a %GHDL_FLAGS% src\uart_tx.vhd src\uart_rx.vhd src\uart_top.vhd tb\tb_uart.vhd || exit /b 1
ghdl -e %GHDL_FLAGS% tb_uart || exit /b 1
ghdl -r %GHDL_FLAGS% tb_uart --wave=sim\uart.ghw || exit /b 1
