// ============================================================
//  UART Transmitter
//  8-N-1 format: 1 start bit, 8 data bits, 1 stop bit
//
//  Parameters:
//    CLK_FREQ   – system clock frequency in Hz
//    BAUD_RATE  – desired baud rate
//
//  Ports:
//    clk      – system clock
//    rst      – synchronous reset (active-high)
//    tx_data  – 8-bit byte to transmit
//    tx_valid – pulse high for 1 cycle to start transmission
//    tx_ready – high when idle / ready to accept next byte
//    tx       – serial output line
// ============================================================
`timescale 1ns/1ps

module uart_tx #(
    parameter CLK_FREQ  = 50_000_000,
    parameter BAUD_RATE = 115_200
)(
    input        clk,
    input        rst,
    input  [7:0] tx_data,
    input        tx_valid,
    output       tx_ready,
    output reg   tx
);

    localparam CLKS_PER_BIT = CLK_FREQ / BAUD_RATE;

    // State machine
    localparam IDLE  = 2'd0;
    localparam START = 2'd1;
    localparam DATA  = 2'd2;
    localparam STOP  = 2'd3;

    reg [1:0]  state;
    reg [15:0] clk_cnt;   // baud clock divider
    reg [2:0]  bit_idx;   // which data bit (0–7)
    reg [7:0]  tx_shift;  // shift register

    assign tx_ready = (state == IDLE);

    always @(posedge clk) begin
        if (rst) begin
            state   <= IDLE;
            tx      <= 1'b1;   // idle line is high
            clk_cnt <= 0;
            bit_idx <= 0;
        end else begin
            case (state)
                // ── Wait for tx_valid ──────────────────────
                IDLE: begin
                    tx      <= 1'b1;
                    clk_cnt <= 0;
                    bit_idx <= 0;
                    if (tx_valid) begin
                        tx_shift <= tx_data;
                        state    <= START;
                    end
                end

                // ── Send start bit (low) ───────────────────
                START: begin
                    tx <= 1'b0;
                    if (clk_cnt == CLKS_PER_BIT - 1) begin
                        clk_cnt <= 0;
                        state   <= DATA;
                    end else
                        clk_cnt <= clk_cnt + 1;
                end

                // ── Shift out 8 data bits, LSB first ───────
                DATA: begin
                    tx <= tx_shift[0];
                    if (clk_cnt == CLKS_PER_BIT - 1) begin
                        clk_cnt  <= 0;
                        tx_shift <= tx_shift >> 1;
                        if (bit_idx == 7) begin
                            bit_idx <= 0;
                            state   <= STOP;
                        end else
                            bit_idx <= bit_idx + 1;
                    end else
                        clk_cnt <= clk_cnt + 1;
                end

                // ── Send stop bit (high) ───────────────────
                STOP: begin
                    tx <= 1'b1;
                    if (clk_cnt == CLKS_PER_BIT - 1) begin
                        clk_cnt <= 0;
                        state   <= IDLE;
                    end else
                        clk_cnt <= clk_cnt + 1;
                end

                default: state <= IDLE;
            endcase
        end
    end
endmodule
