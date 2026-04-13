#!/bin/bash
set -e
echo "▶  UART Transceiver"
iverilog -o sim_uart uart_tb.v uart_tx.v uart_rx.v && vvp sim_uart
