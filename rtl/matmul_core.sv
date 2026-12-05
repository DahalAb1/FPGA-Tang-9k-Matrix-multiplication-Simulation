`timescale 1ns/1ps
// One reused multiplier/accumulator, 4x4 unsigned 8-bit matrices.
module matmul (
    input  logic clk,
    input  logic rst,
    input  logic start,
    input  logic [127:0] A,
    input  logic [127:0] B,
    output logic [287:0] C,
    output logic busy,
    output logic done
);
    localparam IDLE = 0, CALC = 1, STORE = 2;
    logic [1:0] state;
    logic [1:0] row, col, k;
    logic [127:0] matrix_a, matrix_b;
    logic [17:0] sum;
    wire [7:0] a_value, b_value;
    wire [15:0] product;

    assign a_value = matrix_a[(row * 4 + k) * 8 +: 8];
    assign b_value = matrix_b[(k * 4 + col) * 8 +: 8];
    assign product = a_value * b_value;
    assign busy = (state != IDLE);

    always @(posedge clk) begin
        if (rst) begin
            state <= IDLE;
            row <= 0;
            col <= 0;
            k <= 0;
            sum <= 0;
            C <= 0;
            done <= 0;
            matrix_a <= 0;
            matrix_b <= 0;
        end else begin
            done <= 0;
            case (state)
                IDLE: begin
                    if (start) begin
                        matrix_a <= A;
                        matrix_b <= B;
                        row <= 0;
                        col <= 0;
                        k <= 0;
                        sum <= 0;
                        state <= CALC;
                    end
                end
                CALC: begin
                    sum <= sum + product;
                    if (k == 3)
                        state <= STORE;
                    else
                        k <= k + 1;
                end
                STORE: begin
                    C[(row * 4 + col) * 18 +: 18] <= sum;
                    sum <= 0;
                    k <= 0;
                    if (row == 3 && col == 3) begin
                        done <= 1;
                        state <= IDLE;
                    end else begin
                        if (col == 3) begin
                            col <= 0;
                            row <= row + 1;
                        end else begin
                            col <= col + 1;
                        end
                        state <= CALC;
                    end
                end
                default: state <= IDLE;
            endcase
        end
    end
endmodule
