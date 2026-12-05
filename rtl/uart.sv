`timescale 1ns/1ps
// UART format: 115200 baud when CLKS_PER_BIT=234 at 27 MHz; 8N1.
module uart_rx #(
    parameter integer CLKS_PER_BIT = 234
)(
    input  logic       clk,
    input  logic       rst,
    input  logic       serial_in,
    output logic [7:0] data_out,
    output logic       valid
);
    localparam integer TIMER_WIDTH = $clog2(CLKS_PER_BIT + 1);
    localparam [1:0] IDLE=0, START=1, DATA=2, STOP=3;

    logic [1:0] state;
    logic [TIMER_WIDTH-1:0] timer;
    logic [2:0] bit_index;
    logic [7:0] shift_reg;
    logic metastability_stage, serial_sync;

    // A UART signal is asynchronous to the FPGA clock.
    always @(posedge clk) begin
        if (rst) begin
            metastability_stage <= 1;
            serial_sync <= 1;
        end else begin
            metastability_stage <= serial_in;
            serial_sync <= metastability_stage;
        end
    end

    always @(posedge clk) begin
        if (rst) begin
            state <= IDLE;
            timer <= 0;
            bit_index <= 0;
            shift_reg <= 0;
            data_out <= 0;
            valid <= 0;
        end else begin
            valid <= 0;
            case (state)
                IDLE: begin
                    if (!serial_sync) begin
                        timer <= (CLKS_PER_BIT - 1) / 2;
                        state <= START;
                    end
                end
                START: begin
                    if (timer != 0)
                        timer <= timer - 1'b1;
                    else if (!serial_sync)
                        begin
                            timer <= CLKS_PER_BIT - 1;
                            bit_index <= 0;
                            state <= DATA;
                        end
                    else
                        state <= IDLE;  // False start
                end
                DATA: begin
                    if (timer != 0)
                        timer <= timer - 1'b1;
                    else begin
                        shift_reg[bit_index] <= serial_sync;
                        timer <= CLKS_PER_BIT - 1;
                        if (bit_index == 7)
                            state <= STOP;
                        else
                            bit_index <= bit_index + 1'b1;
                    end
                end
                STOP: begin
                    if (timer != 0)
                        timer <= timer - 1'b1;
                    else begin
                        if (serial_sync) begin
                            data_out <= shift_reg;
                            valid <= 1;
                        end
                        state <= IDLE;
                    end
                end
                default: state <= IDLE;
            endcase
        end
    end
endmodule

module uart_tx #(
    parameter integer CLKS_PER_BIT = 234
)(
    input  logic       clk,
    input  logic       rst,
    input  logic       send,
    input  logic [7:0] data_in,
    output logic       serial_out,
    output logic       busy
);
    localparam integer TIMER_WIDTH = $clog2(CLKS_PER_BIT + 1);
    localparam [1:0] IDLE=0, START=1, DATA=2, STOP=3;

    logic [1:0] state;
    logic [TIMER_WIDTH-1:0] timer;
    logic [2:0] bit_index;
    logic [7:0] held_data;

    always @(posedge clk) begin
        if (rst) begin
            state <= IDLE;
            timer <= 0;
            bit_index <= 0;
            held_data <= 0;
            serial_out <= 1;
            busy <= 0;
        end else begin
            case (state)
                IDLE: begin
                    serial_out <= 1;
                    busy <= 0;
                    if (send) begin
                        held_data <= data_in;
                        serial_out <= 0;  // Start bit
                        busy <= 1;
                        timer <= CLKS_PER_BIT - 1;
                        state <= START;
                    end
                end
                START: begin
                    if (timer != 0)
                        timer <= timer - 1'b1;
                    else begin
                        serial_out <= held_data[0];
                        bit_index <= 0;
                        timer <= CLKS_PER_BIT - 1;
                        state <= DATA;
                    end
                end
                DATA: begin
                    if (timer != 0)
                        timer <= timer - 1'b1;
                    else if (bit_index == 7) begin
                        serial_out <= 1;  // Stop bit
                        timer <= CLKS_PER_BIT - 1;
                        state <= STOP;
                    end else begin
                        bit_index <= bit_index + 1'b1;
                        serial_out <= held_data[bit_index + 1'b1];
                        timer <= CLKS_PER_BIT - 1;
                    end
                end
                STOP: begin
                    if (timer != 0)
                        timer <= timer - 1'b1;
                    else begin
                        busy <= 0;
                        state <= IDLE;
                    end
                end
                default: state <= IDLE;
            endcase
        end
    end
endmodule


