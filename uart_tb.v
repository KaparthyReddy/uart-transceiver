// ============================================================
//  Testbench: UART Transceiver — Loopback Test
//
//  TX wire connected directly to RX input.
//  Sends the string "HELLO\n" byte by byte, verifies each
//  received byte matches what was sent.
//
//  CLK_FREQ lowered to 1 MHz and BAUD_RATE to 115_200
//  so simulation finishes in reasonable sim time.
// ============================================================
`timescale 1ns/1ps

module uart_tb;

    // Use scaled-down clock so sim isn't billions of cycles
    localparam CLK_FREQ  = 1_000_000;
    localparam BAUD_RATE = 100_000;   // ~10 clks / bit

    reg clk = 0, rst = 1;
    always #500 clk = ~clk;       // 1 MHz → period = 1000 ns

    // ─── DUT wiring ──────────────────────────────────────────
    wire        tx_line;
    reg  [7:0]  tx_data;
    reg         tx_valid;
    wire        tx_ready;

    wire [7:0]  rx_data;
    wire        rx_done;
    wire        rx_error;

    uart_tx #(.CLK_FREQ(CLK_FREQ), .BAUD_RATE(BAUD_RATE)) TX (
        .clk(clk), .rst(rst),
        .tx_data(tx_data), .tx_valid(tx_valid),
        .tx_ready(tx_ready), .tx(tx_line)
    );

    uart_rx #(.CLK_FREQ(CLK_FREQ), .BAUD_RATE(BAUD_RATE)) RX (
        .clk(clk), .rst(rst),
        .rx(tx_line),
        .rx_data(rx_data), .rx_done(rx_done), .rx_error(rx_error)
    );

    // ─── Test payload ─────────────────────────────────────────
    localparam NUM_BYTES = 6;
    reg [7:0] msg [0:NUM_BYTES-1];

    initial begin
        msg[0] = 8'h48; // 'H'
        msg[1] = 8'h45; // 'E'
        msg[2] = 8'h4C; // 'L'
        msg[3] = 8'h4C; // 'L'
        msg[4] = 8'h4F; // 'O'
        msg[5] = 8'h0A; // '\n'
    end

    // ─── Scoreboard ──────────────────────────────────────────
    integer sent_idx  = 0;
    integer recv_idx  = 0;
    integer pass_cnt  = 0;
    integer fail_cnt  = 0;

    // Receive monitor
    always @(posedge clk) begin
        if (rx_done) begin
            if (rx_error) begin
                $display("  [RX] Framing error on byte %0d!", recv_idx);
                fail_cnt = fail_cnt + 1;
            end else if (rx_data === msg[recv_idx]) begin
                $display("  [RX] byte %0d: 0x%02X ('%s')  ✓",
                    recv_idx, rx_data,
                    (rx_data >= 8'h20 && rx_data < 8'h7F) ? rx_data : 8'h2E);
                pass_cnt = pass_cnt + 1;
            end else begin
                $display("  [RX] byte %0d: got 0x%02X, expected 0x%02X  ✗",
                    recv_idx, rx_data, msg[recv_idx]);
                fail_cnt = fail_cnt + 1;
            end
            recv_idx = recv_idx + 1;
        end
    end

    // ─── Transmit task ───────────────────────────────────────
    task send_byte;
        input [7:0] b;
        begin
            @(posedge clk);
            tx_data  = b;
            tx_valid = 1;
            @(posedge clk);
            tx_valid = 0;
            // Wait until TX goes idle before next byte
            wait (tx_ready == 1'b1);
            @(posedge clk);
        end
    endtask

    // ─── Main simulation ─────────────────────────────────────
    integer k;
    initial begin
        $dumpfile("uart_wave.vcd");
        $dumpvars(0, uart_tb);

        tx_data  = 0;
        tx_valid = 0;

        repeat(5) @(posedge clk);
        rst = 0;
        repeat(3) @(posedge clk);

        $display("");
        $display("  UART Transceiver — Loopback Test");
        $display("  CLK=%0d Hz  BAUD=%0d  clks/bit=%0d",
            CLK_FREQ, BAUD_RATE, CLK_FREQ/BAUD_RATE);
        $display("  Sending: H E L L O \\n");
        $display("  ─────────────────────────────────────");

        for (k = 0; k < NUM_BYTES; k = k+1) begin
            $display("  [TX] sending 0x%02X", msg[k]);
            send_byte(msg[k]);
        end

        // Allow last byte to fully receive
        repeat (CLK_FREQ / BAUD_RATE * 15) @(posedge clk);

        $display("  ─────────────────────────────────────");
        $display("  Bytes sent: %0d  Passed: %0d  Failed: %0d",
            NUM_BYTES, pass_cnt, fail_cnt);

        if (fail_cnt == 0 && pass_cnt == NUM_BYTES)
            $display("  ✓  PASS — all bytes transmitted and received correctly!");
        else
            $display("  ✗  FAIL — check uart_wave.vcd");

        $display("");
        $finish;
    end
endmodule
