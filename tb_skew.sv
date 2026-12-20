// Unit testbench for the skew modules you write: input_skew and output_deskew.
// See skew_spec.md for what each module must do.
//
// Checks that lane i of input_skew delays its data by i cycles, and that
// lane i of output_deskew delays its data by NUM_LANES-1-i cycles.
`timescale 1ns/1ps

module tb_skew;

    localparam int NUM_LANES  = 4;
    localparam int DATA_WIDTH = 8;
    localparam int NUM_CYCLES = 24;   // cycles of random data to push through

    logic                              clk = 0;
    logic                              rst_n = 0;
    logic [NUM_LANES*DATA_WIDTH-1:0]   in_data = '0;
    logic [NUM_LANES*DATA_WIDTH-1:0]   skew_out;
    logic [NUM_LANES*DATA_WIDTH-1:0]   deskew_out;

    input_skew    #(.NUM_LANES(NUM_LANES), .DATA_WIDTH(DATA_WIDTH)) u_skew (
        .clk(clk), .rst_n(rst_n), .in_data(in_data), .out_data(skew_out));
    output_deskew #(.NUM_LANES(NUM_LANES), .DATA_WIDTH(DATA_WIDTH)) u_deskew (
        .clk(clk), .rst_n(rst_n), .in_data(in_data), .out_data(deskew_out));

    always #5 clk = ~clk;

    logic [NUM_LANES*DATA_WIDTH-1:0] history [0:NUM_CYCLES-1];
    int cycle, lane, errors, checked;
    logic [DATA_WIDTH-1:0] got, expected;

    initial begin
        errors  = 0;
        checked = 0;

        repeat (3) @(posedge clk);
        @(negedge clk);
        rst_n = 1;

        // Drive a new random vector each cycle (at the falling edge), then
        // look at the outputs just after it. A lane with delay d should show
        // the vector that was driven d cycles earlier.
        for (cycle = 0; cycle < NUM_CYCLES; cycle++) begin
            in_data = {$random, $random};
            history[cycle] = in_data;
            #1;
            for (lane = 0; lane < NUM_LANES; lane++) begin
                // input_skew: lane i delayed by i
                if (cycle - lane >= 0) begin
                    expected = history[cycle-lane][lane*DATA_WIDTH +: DATA_WIDTH];
                    got      = skew_out[lane*DATA_WIDTH +: DATA_WIDTH];
                    checked++;
                    if (got !== expected) begin
                        errors++;
                        $display("input_skew lane %0d, cycle %0d: got %h expected %h",
                                 lane, cycle, got, expected);
                    end
                end
                // output_deskew: lane i delayed by NUM_LANES-1-i
                if (cycle - (NUM_LANES-1-lane) >= 0) begin
                    expected = history[cycle-(NUM_LANES-1-lane)][lane*DATA_WIDTH +: DATA_WIDTH];
                    got      = deskew_out[lane*DATA_WIDTH +: DATA_WIDTH];
                    checked++;
                    if (got !== expected) begin
                        errors++;
                        $display("output_deskew lane %0d, cycle %0d: got %h expected %h",
                                 lane, cycle, got, expected);
                    end
                end
            end
            @(negedge clk);
        end

        if (errors == 0)
            $display("PASS: %0d lane checks, input_skew and output_deskew both correct", checked);
        else
            $display("FAIL: %0d errors out of %0d checks", errors, checked);
        $finish;
    end

endmodule