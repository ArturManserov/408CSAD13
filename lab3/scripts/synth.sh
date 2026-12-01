#!/usr/bin/env bash
# Синтез і P&R для Lattice iCE40 HX8K (ct256), 50 МГц.
# Плагін ghdl-yosys не потрібен: VHDL спершу перетворюється на Verilog.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build && cd build
ghdl --synth --std=08 --out=verilog ../src/uart_tx.vhd ../src/uart_rx.vhd ../src/uart_top.vhd -e uart_top > uart_top.v
yosys -p "read_verilog uart_top.v; synth_ice40 -top uart_top -json uart.json; tee -o stat.txt stat"
nextpnr-ice40 --hx8k --package ct256 --json uart.json --freq 50 --pcf-allow-unconstrained --seed 1 2>&1 | tee pnr.log
grep -E "Max frequency" pnr.log | tail -1
