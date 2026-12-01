@echo off
rem Синтез і P&R для iCE40 HX8K ct256 (OSS CAD Suite)
cd /d "%~dp0.."
if not exist build mkdir build
cd build
ghdl --synth --std=08 --out=verilog ..\src\uart_tx.vhd ..\src\uart_rx.vhd ..\src\uart_top.vhd -e uart_top > uart_top.v || exit /b 1
yosys -p "read_verilog uart_top.v; synth_ice40 -top uart_top -json uart.json; tee -o stat.txt stat" || exit /b 1
nextpnr-ice40 --hx8k --package ct256 --json uart.json --freq 50 --pcf-allow-unconstrained --seed 1 || exit /b 1
