@echo off
rem Симуляція UART у GHDL (OSS CAD Suite: спершу запусти environment.bat)
cd /d "%~dp0.."
if not exist build mkdir build
cd build
ghdl -a --std=08 ..\src\uart_tx.vhd ..\src\uart_rx.vhd ..\src\uart_top.vhd ..\tb\uart_tb.vhd || exit /b 1
ghdl -e --std=08 uart_tb || exit /b 1
ghdl -r --std=08 uart_tb --vcd=uart_tb.vcd || exit /b 1
echo Осцилограми: build\uart_tb.vcd
