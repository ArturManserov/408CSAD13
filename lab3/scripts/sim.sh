#!/usr/bin/env bash
# Симуляція UART у GHDL (VHDL-2008). Результат: build/uart_tb.vcd
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build && cd build
ghdl -a --std=08 ../src/uart_tx.vhd ../src/uart_rx.vhd ../src/uart_top.vhd ../tb/uart_tb.vhd
ghdl -e --std=08 uart_tb
ghdl -r --std=08 uart_tb --vcd=uart_tb.vcd
echo "Осцилограми: build/uart_tb.vcd (gtkwave build/uart_tb.vcd)"
