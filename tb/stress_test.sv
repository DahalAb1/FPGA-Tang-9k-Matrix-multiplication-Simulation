`timescale 1ns/1ps

// Simulation-only tests for the existing `matmul` module.
module stress_test;
    logic clk = 0;
    logic rst = 1;
    logic start = 0;
    logic [127:0] A = 0, B = 0;
    wire [287:0] C;
    wire busy, done;

    integer clock_edges = 0;
    integer test_number;

    matmul dut (
        .clk(clk), .rst(rst), .start(start),
        .A(A), .B(B), .C(C), .busy(busy), .done(done)
    );

    always #5 clk = ~clk;
    always @(posedge clk)
        clock_edges <= clock_edges + 1;

    task automatic run_case(input integer mode);
        integer n, r, c, k;
        integer expected, begin_edge, elapsed;
        begin
            // Supply fresh matrices while the engine is idle.
            @(negedge clk);
            for (n = 0; n < 16; n = n + 1) begin
                case (mode)
                    0: begin // Zero matrix times maximum-valued matrix
                        A[n*8 +: 8] = 0;
                        B[n*8 +: 8] = 255;
                    end
                    1: begin // Matrix times identity matrix
                        A[n*8 +: 8] = n + 1;
                        B[n*8 +: 8] = (n/4 == n%4) ? 1 : 0;
                    end
                    2: begin // Maximum input values: checks 18-bit sums
                        A[n*8 +: 8] = 255;
                        B[n*8 +: 8] = 255;
                    end
                    3: begin // Matrix times an all-ones matrix
                        A[n*8 +: 8] = n + 1;
                        B[n*8 +: 8] = 1;
                    end
                    default: begin // Independent random input matrices
                        A[n*8 +: 8] = $random;
                        B[n*8 +: 8] = $random;
                    end
                endcase
            end

            if (busy !== 1'b0)
                $fatal(1, "Engine was busy before test %0d", mode);

            begin_edge = clock_edges;
            start = 1;
            @(negedge clk);
            start = 0;
            if (busy !== 1'b1)
                $fatal(1, "Busy was not asserted for test %0d", mode);

            wait (done === 1'b1);
            #1; // Allow clock-triggered register changes to complete.

            elapsed = clock_edges - begin_edge;
            if (elapsed != 81)
                $fatal(1, "Unexpected cycle count %0d, expected 81", elapsed);
            if (busy !== 1'b0)
                $fatal(1, "Busy remained high after completion");

            // Independent software-style triple-loop reference calculation.
            for (r = 0; r < 4; r = r + 1) begin
                for (c = 0; c < 4; c = c + 1) begin
                    expected = 0;
                    for (k = 0; k < 4; k = k + 1)
                        expected = expected +
                            A[(r*4+k)*8 +: 8] * B[(k*4+c)*8 +: 8];
                    if (C[(r*4+c)*18 +: 18] !== expected[17:0])
                        $fatal(1, "Test %0d FAILED at C[%0d,%0d]: expected %0d, got %0d",
                               mode, r, c, expected, C[(r*4+c)*18 +: 18]);
                end
            end
            $display("PASS test %0d (%0d clock cycles)", mode, elapsed);
        end
    endtask

    initial begin
        repeat (2) @(negedge clk);
        rst = 0;
        // Four edge cases plus 40 different random pairs of matrices.
        for (test_number = 0; test_number < 44; test_number = test_number + 1)
            run_case(test_number);
        $display("ALL 44 TESTS PASSED");
        $finish;
    end

    initial begin
        #100000;
        $fatal(1, "Timed out waiting for accelerator");
    end
endmodule
