// Self-checking testbench: streams a NUM_ROWS x ARRAY_SIZE matrix A through
// an ARRAY_SIZE x ARRAY_SIZE weight-stationary array holding W, and compares
// against a plain triple-loop matmul.
`timescale 1ns/1ps

module tb_systolic_array;

    localparam int ARRAY_SIZE       = 4;
    localparam int NUM_ROWS         = 6;    // rows of A streamed through
    localparam int ACTIVATION_WIDTH = 8;
    localparam int SUM_WIDTH        = 32;

    logic                                    clk = 0;
    logic                                    rst_n = 0;
    logic                                    load_weight = 0;
    logic [ARRAY_SIZE*ACTIVATION_WIDTH-1:0]  weight_in = '0;
    logic [ARRAY_SIZE*ACTIVATION_WIDTH-1:0]  activation_in = '0;
    logic [ARRAY_SIZE*SUM_WIDTH-1:0]         sum_out;

    systolic_array #(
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
        $dumpfile("tb_systolic_array.vcd");
        $dumpvars(0, tb_systolic_array);

        seed = 1234;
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

        // load weights, last row first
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

        // Stream A with row skew and collect results as they emerge.
        // At cycle t drive A[t-row][row] on row `row`; C[m][col] is visible
        // at cycle m + ARRAY_SIZE + col.
        for (t = 0; t < NUM_ROWS + 2*ARRAY_SIZE + 2; t++) begin
            for (row = 0; row < ARRAY_SIZE; row++) begin
                if (t - row >= 0 && t - row < NUM_ROWS) begin
                    value = A[t-row][row];
                    activation_in[row*ACTIVATION_WIDTH +: ACTIVATION_WIDTH] = value;
                end else
                    activation_in[row*ACTIVATION_WIDTH +: ACTIVATION_WIDTH] = '0;
            end
            @(posedge clk);   // inputs captured by the PEs on this edge
            #1;               // outputs of this cycle are now visible
            // Outputs visible after the edge that ended cycle t correspond
            // to "cycle t+1" in the derivation: m + ARRAY_SIZE + col == t + 1.
            for (col = 0; col < ARRAY_SIZE; col++) begin
                m = t + 1 - ARRAY_SIZE - col;
                if (m >= 0 && m < NUM_ROWS)
                    actual[m][col] = $signed(sum_out[col*SUM_WIDTH +: SUM_WIDTH]);
            end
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
            $display("PASS: %0d x %0d matmul through %0dx%0d array matches reference",
                     NUM_ROWS, ARRAY_SIZE, ARRAY_SIZE, ARRAY_SIZE);
        else
            $display("FAIL: %0d mismatches", errors);

        $finish;
    end

endmodule