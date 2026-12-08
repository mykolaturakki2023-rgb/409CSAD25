#!/usr/bin/env sh
# Компіляція і запуск симуляції UART у GHDL (VHDL-2008).
# Результат: sim/uart.ghw (файл хвиль для GTKWave, зберігає назви станів FSM).
# Запуск з будь-якої теки: sh sim/run_sim.sh
# Відкрити хвилі:          gtkwave sim/uart.ghw sim/uart.gtkw
set -e
cd "$(dirname "$0")/.."

WORK=sim/work
mkdir -p "$WORK"
rm -f "$WORK"/work-obj08.cf   # чиста бібліотека work при кожному запуску
GHDL_FLAGS="--std=08 --workdir=$WORK"

ghdl -a $GHDL_FLAGS src/uart_tx.vhd src/uart_rx.vhd src/uart_top.vhd tb/tb_uart.vhd
ghdl -e $GHDL_FLAGS tb_uart
ghdl -r $GHDL_FLAGS tb_uart --wave=sim/uart.ghw
