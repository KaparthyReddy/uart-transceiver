// ============================================================
//  UART Receiver
//  8-N-1 format: 1 start bit, 8 data bits, 1 stop bit
//  Samples the data bit at the CENTRE of each bit period for
//  maximum noise immunity.
//
//  Ports:
//    clk      – system clock
//    rst      – synchronous reset (active-high)
//    rx       – serial input line
//    rx_data  – received byte (valid when rx_done pulses)
//    rx_done  – pulses high for 1 cycle when byte received
//    rx_error – pulses high if stop bit was not 1 (framing error)
// ============================================================
`timescale 1ns/1ps

module uart_rx #(
    parameter CLK_FREQ  = 50_000_000,
    parameter BAUD_RATE = 115_200
)(
    input        clk,
    input        rst,
    input        rx,
    output reg [7:0] rx_data,
    output reg   rx_done,
    output reg   rx_error
);

    localparam CLKS_PER_BIT  = CLK_FREQ / BAUD_RATE;
    localparam HALF_BIT      = CLKS_PER_BIT / 2;

    localparam IDLE  = 2'd0;
    localparam START = 2'd1;
    localparam DATA  = 2'd2;
    localparam STOP  = 2'd3;

    reg [1:0]  state;
    reg [15:0] clk_cnt;
    reg [2:0]  bit_idx;
    reg [7:0]  rx_shift;
    reg        rx_sync1, rx_sync2;  // 2-FF synchroniser

    // Synchronise rx to avoid metastability
    always @(posedge clk) begin
        rx_sync1 <= rx;
        rx_sync2 <= rx_sync1;
    end

    wire rx_in = rx_sync2;

    always @(posedge clk) begin
        if (rst) begin
            state   <= IDLE;
            clk_cnt <= 0;
            bit_idx <= 0;
            rx_data <= 0;
            rx_done <= 0;
            rx_error<= 0;
        end else begin
            rx_done  <= 0;
            rx_error <= 0;

            case (state)
                // ── Wait for start bit (falling edge) ──────
                IDLE: begin
                    clk_cnt <= 0;
                    bit_idx <= 0;
                    if (rx_in == 1'b0)      // start bit detected
                        state <= START;
                end

                // ── Wait half a bit period → sample centre ─
                START: begin
                    if (clk_cnt == HALF_BIT - 1) begin
                        clk_cnt <= 0;
                        if (rx_in == 1'b0)  // still low → valid start
                            state <= DATA;
                        else
                            state <= IDLE;  // glitch, ignore
                    end else
                        clk_cnt <= clk_cnt + 1;
                end

                // ── Sample 8 data bits at centre ───────────
                DATA: begin
                    if (clk_cnt == CLKS_PER_BIT - 1) begin
                        clk_cnt          <= 0;
                        rx_shift[bit_idx] <= rx_in;
                        if (bit_idx == 7) begin
                            bit_idx <= 0;
                            state   <= STOP;
                        end else
                            bit_idx <= bit_idx + 1;
                    end else
                        clk_cnt <= clk_cnt + 1;
                end

                // ── Verify stop bit ────────────────────────
                STOP: begin
                    if (clk_cnt == CLKS_PER_BIT - 1) begin
                        rx_data <= rx_shift;
                        rx_done <= 1'b1;
                        if (rx_in != 1'b1)
                            rx_error <= 1'b1;   // framing error
                        clk_cnt  <= 0;
                        state    <= IDLE;
                    end else
                        clk_cnt <= clk_cnt + 1;
                end

                default: state <= IDLE;
            endcase
        end
    end
endmodule
