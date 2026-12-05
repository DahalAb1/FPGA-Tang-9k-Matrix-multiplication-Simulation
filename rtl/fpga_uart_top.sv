`timescale 1ns/1ps
// Send exactly 16 bytes of A, then 16 bytes of B, row by row.
// Receive 16 results, 3 bytes each (least significant byte first).
module fpga_uart_top #(
    parameter integer CLKS_PER_BIT = 234
)(
    input  logic clk,
    input  logic rst,
    input  logic uart_rxd,
    output logic uart_txd
);
    logic [7:0] rx_byte;
    logic rx_valid;
    uart_rx #(.CLKS_PER_BIT(CLKS_PER_BIT)) receiver (
        .clk(clk), .rst(rst), .serial_in(uart_rxd),
        .data_out(rx_byte), .valid(rx_valid)
    );

    logic tx_send, tx_busy;
    logic [7:0] tx_byte;
    uart_tx #(.CLKS_PER_BIT(CLKS_PER_BIT)) transmitter (
        .clk(clk), .rst(rst), .send(tx_send),
        .data_in(tx_byte), .serial_out(uart_txd), .busy(tx_busy)
    );

    logic [127:0] matrix_a, matrix_b;
    wire [287:0] matrix_c;
    logic mat_start;
    wire mat_done;
    matmul core (
        .clk(clk), .rst(rst), .start(mat_start),
        .A(matrix_a), .B(matrix_b), .C(matrix_c),
        .busy(), .done(mat_done)
    );

    localparam [2:0]
        RECEIVE=0, START_MATMUL=1, WAIT_MATMUL=2,
        SEND_BYTE=3, WAIT_TX_BUSY=4, WAIT_TX_IDLE=5;
    logic [2:0] state;
    logic [5:0] received_count;
    logic [3:0] result_index;
    logic [1:0] byte_index;
    wire [17:0] selected_result;
    assign selected_result = matrix_c[result_index*18 +: 18];

    always @(posedge clk) begin
        if (rst) begin
            state <= RECEIVE;
            received_count <= 0;
            matrix_a <= 0;
            matrix_b <= 0;
            mat_start <= 0;
            tx_send <= 0;
            tx_byte <= 0;
            result_index <= 0;
            byte_index <= 0;
        end else begin
            mat_start <= 0;
            tx_send <= 0;
            case (state)
                RECEIVE: if (rx_valid) begin
                    if (received_count < 16)
                        matrix_a[received_count*8 +: 8] <= rx_byte;
                    else
                        matrix_b[(received_count-16)*8 +: 8] <= rx_byte;

                    if (received_count == 31) begin
                        received_count <= 0;
                        state <= START_MATMUL;
                    end else
                        received_count <= received_count + 1'b1;
                end

                START_MATMUL: begin
                    mat_start <= 1;
                    state <= WAIT_MATMUL;
                end

                WAIT_MATMUL: if (mat_done) begin
                    result_index <= 0;
                    byte_index <= 0;
                    state <= SEND_BYTE;
                end

                SEND_BYTE: if (!tx_busy) begin
                    case (byte_index)
                        0: tx_byte <= selected_result[7:0];
                        1: tx_byte <= selected_result[15:8];
                        default: tx_byte <= {6'b0, selected_result[17:16]};
                    endcase
                    tx_send <= 1;
                    state <= WAIT_TX_BUSY;
                end

                WAIT_TX_BUSY: if (tx_busy)
                    state <= WAIT_TX_IDLE;

                WAIT_TX_IDLE: if (!tx_busy) begin
                    if (byte_index != 2)
                        byte_index <= byte_index + 1'b1;
                    else begin
                        byte_index <= 0;
                        result_index <= result_index + 1'b1;
                    end

                    if (byte_index == 2 && result_index == 15)
                        state <= RECEIVE;
                    else
                        state <= SEND_BYTE;
                end

                default: state <= RECEIVE;
            endcase
        end
    end
endmodule


