`timescale 1ns/1ps
// Actual board pins: clock (27 MHz), S1 reset button, USB UART RX/TX.
// S1 is active-low; hold it during reset, then release before sending data.
module board_top (
    input  logic clk,
    input  logic btn_n,
    input  logic uart_rxd,
    output logic uart_txd
);
    wire rst = ~btn_n;
    fpga_uart_top #(.CLKS_PER_BIT(234)) accelerator (
        .clk(clk), .rst(rst),
        .uart_rxd(uart_rxd), .uart_txd(uart_txd)
    );
endmodule
