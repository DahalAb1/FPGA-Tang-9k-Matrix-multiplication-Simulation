`timescale 1ns/1ps
module uart_system_test;
    localparam integer CLOCKS_PER_BIT = 8; // Fast UART for simulation only

    logic clk = 0;
    always #5 clk = ~clk;
    logic rst = 1;
    logic uart_rxd = 1;
    wire uart_txd;

    fpga_uart_top #(.CLKS_PER_BIT(CLOCKS_PER_BIT)) dut (
        .clk(clk), .rst(rst), .uart_rxd(uart_rxd), .uart_txd(uart_txd)
    );

    // This receiver acts as the Mac, collecting FPGA replies.
    wire [7:0] received_byte;
    wire received_valid;
    uart_rx #(.CLKS_PER_BIT(CLOCKS_PER_BIT)) mac_receiver (
        .clk(clk), .rst(rst), .serial_in(uart_txd),
        .data_out(received_byte), .valid(received_valid)
    );

    logic [7:0] replies[0:95];
    integer reply_count = 0;
    always @(posedge clk) begin
        if (received_valid) begin
            if (reply_count >= 96)
                $fatal(1, "Too many reply bytes");
            replies[reply_count] = received_byte;
            reply_count = reply_count + 1;
        end
    end

    // Transmit a UART byte, least significant bit first.
    task automatic send_byte(input logic [7:0] value);
        integer bit_no;
        begin
            @(negedge clk);
            uart_rxd = 0; // start bit
            repeat (CLOCKS_PER_BIT) @(negedge clk);
            for (bit_no = 0; bit_no < 8; bit_no = bit_no + 1) begin
                uart_rxd = value[bit_no];
                repeat (CLOCKS_PER_BIT) @(negedge clk);
            end
            uart_rxd = 1; // stop bit
            repeat (CLOCKS_PER_BIT) @(negedge clk);
        end
    endtask

    task automatic check_results(input integer round_no, input integer expected);
        integer idx, got;
        begin
            wait (reply_count >= (round_no+1)*48);
            for (idx = 0; idx < 16; idx = idx + 1) begin
                got = {replies[round_no*48+idx*3+2],
                       replies[round_no*48+idx*3+1],
                       replies[round_no*48+idx*3]};
                if (round_no == 0) begin
                    if (got !== idx+1)
                        $fatal(1, "Identity mismatch at %0d: got %0d", idx, got);
                end else if (got !== expected)
                    $fatal(1, "Maximum-value mismatch at %0d: got %0d", idx, got);
            end
            $display("PASS: UART round trip %0d (32 input bytes, 48 output bytes)", round_no+1);
        end
    endtask

    integer i;
    initial begin
        repeat (5) @(negedge clk);
        rst = 0;

        // Test 1: A = [1..16], B = identity. Expect result A.
        for (i=0; i<16; i=i+1) send_byte(i+1);
        for (i=0; i<16; i=i+1)
            send_byte((i/4 == i%4) ? 1 : 0);
        check_results(0, 0);

        // Test 2: A and B filled with 255.
        // Every result should equal 4*255*255 = 260100.
        for (i=0; i<32; i=i+1) send_byte(255);
        check_results(1, 260100);

        $display("ALL UART INTEGRATION TESTS PASSED");
        $finish;
    end

    initial begin
        #1000000;
        $fatal(1, "Timeout waiting for UART response");
    end
endmodule
