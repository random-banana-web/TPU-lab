// Self-checking testbench for matmul_unit.

`timescale 1ns/1ps

module tb_matmul_unit;

    localparam int ARRAY_SIZE       = 4;
    localparam int NUM_ROWS         = 6;    // rows of A streamed through
    localparam int ACTIVATION_WIDTH = 8;
    localparam int SUM_WIDTH        = 32;

    // Clock edges from presenting row m until clean row C[m] is visible,
    // counting the edge that captures row m as the first.
    localparam int LATENCY = 2*ARRAY_SIZE - 1;

    logic                                    clk = 0;
    logic                                    rst_n = 0;
    logic                                    load_weight = 0;
    logic [ARRAY_SIZE*ACTIVATION_WIDTH-1:0]  weight_in = '0;
    logic [ARRAY_SIZE*ACTIVATION_WIDTH-1:0]  activation_in = '0;
    logic [ARRAY_SIZE*SUM_WIDTH-1:0]         sum_out;

    matmul_unit #(
        .ARRAY_SIZE       (ARRAY_SIZE),
        .ACTIVATION_WIDTH (ACTIVATION_WIDTH),
        .SUM_WIDTH        (SUM_WIDTH)
    ) dut (
        .clk           (clk),
        .rst_n         (rst_n),
        .load_weight   (load_weight),
        .weight_in     (weight_in),
        .activation_in (activation_in),
        .sum_out       (sum_out)
    );

    always #5 clk = ~clk;

    int A        [0:NUM_ROWS-1][0:ARRAY_SIZE-1];
    int W        [0:ARRAY_SIZE-1][0:ARRAY_SIZE-1];
    int expected [0:NUM_ROWS-1][0:ARRAY_SIZE-1];
    int actual   [0:NUM_ROWS-1][0:ARRAY_SIZE-1];

    int row, col, m, k, t, seed, errors;
    logic signed [ACTIVATION_WIDTH-1:0] value;

    initial begin
        $dumpfile("tb_matmul_unit.vcd");
        $dumpvars(0, tb_matmul_unit);

        seed = 4321;
        for (m = 0; m < NUM_ROWS; m++)
            for (k = 0; k < ARRAY_SIZE; k++) begin
                value = $random(seed);
                A[m][k] = value;
            end
        for (row = 0; row < ARRAY_SIZE; row++)
            for (col = 0; col < ARRAY_SIZE; col++) begin
                value = $random(seed);
                W[row][col] = value;
            end

        // reference result
        for (m = 0; m < NUM_ROWS; m++)
            for (col = 0; col < ARRAY_SIZE; col++) begin
                expected[m][col] = 0;
                for (k = 0; k < ARRAY_SIZE; k++)
                    expected[m][col] += A[m][k] * W[k][col];
                actual[m][col] = 32'hdeadbeef;   // junk: catches outputs that never show up
            end

        // reset
        repeat (3) @(posedge clk);
        #1 rst_n = 1;

        // load weights, last row first (same as for the bare array)
        for (t = 0; t < ARRAY_SIZE; t++) begin
            @(negedge clk);
            load_weight = 1;
            for (col = 0; col < ARRAY_SIZE; col++) begin
                value = W[ARRAY_SIZE-1-t][col];
                weight_in[col*ACTIVATION_WIDTH +: ACTIVATION_WIDTH] = value;
            end
        end
        @(negedge clk);
        load_weight = 0;
        weight_in   = '0;

        // Stream plain rows of A, one per cycle, then zeros to flush. After
        // the edge that ends cycle t, the clean row visible is
        // m = t + 1 - LATENCY.
        for (t = 0; t < NUM_ROWS + LATENCY + 1; t++) begin
            for (col = 0; col < ARRAY_SIZE; col++) begin
                if (t < NUM_ROWS) begin
                    value = A[t][col];
                    activation_in[col*ACTIVATION_WIDTH +: ACTIVATION_WIDTH] = value;
                end else
                    activation_in[col*ACTIVATION_WIDTH +: ACTIVATION_WIDTH] = '0;
            end
            @(posedge clk);   // inputs captured on this edge
            #1;               // outputs of this edge are now visible
            m = t + 1 - LATENCY;
            if (m >= 0 && m < NUM_ROWS)
                for (col = 0; col < ARRAY_SIZE; col++)
                    actual[m][col] = $signed(sum_out[col*SUM_WIDTH +: SUM_WIDTH]);
            @(negedge clk);
        end

        // compare
        errors = 0;
        for (m = 0; m < NUM_ROWS; m++)
            for (col = 0; col < ARRAY_SIZE; col++)
                if (actual[m][col] !== expected[m][col]) begin
                    errors++;
                    $display("MISMATCH C[%0d][%0d]: got %0d expected %0d",
                             m, col, actual[m][col], expected[m][col]);
                end

        if (errors == 0)
            $display("PASS: %0d x %0d matmul through matmul_unit (latency %0d edges) matches reference",
                     NUM_ROWS, ARRAY_SIZE, LATENCY);
        else
            $display("FAIL: %0d mismatches", errors);

        $finish;
    end

endmodule