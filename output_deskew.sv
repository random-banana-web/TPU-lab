// Output de-skew: lane i of the bus is delayed by NUM_LANES-1-i cycles.
// The last lane is a plain wire and lane 0 gets the longest delay. The
// systolic array's result columns come out staggered (column c is c
// cycles after column 0); this lines them back up on the same cycle.
module output_deskew #(
    parameter int NUM_LANES  = 4,
    parameter int DATA_WIDTH = 8
) (
    input  logic                             clk,
    input  logic                             rst_n,
    input  logic [NUM_LANES*DATA_WIDTH-1:0]  in_data,
    output logic [NUM_LANES*DATA_WIDTH-1:0]  out_data
);

    genvar lane;
    generate
        for (lane = 0; lane < NUM_LANES; lane++) begin : g_lane

            localparam int DELAY = NUM_LANES - 1 - lane;

            if (DELAY == 0) begin : g_no_delay
                assign out_data[lane*DATA_WIDTH +: DATA_WIDTH] = in_data[lane*DATA_WIDTH +: DATA_WIDTH];

            end else begin : g_delay
                // chain of DELAY registers; stage 0 samples the input
                logic [DATA_WIDTH-1:0] delay_chain [0:DELAY-1];

                always_ff @(posedge clk) begin
                    if (!rst_n) begin
                        for (int stage = 0; stage < DELAY; stage++)
                            delay_chain[stage] <= '0;
                    end else begin
                        delay_chain[0] <= in_data[lane*DATA_WIDTH +: DATA_WIDTH];
                        for (int stage = 1; stage < DELAY; stage++)
                            delay_chain[stage] <= delay_chain[stage-1];
                    end
                end

                assign out_data[lane*DATA_WIDTH +: DATA_WIDTH] = delay_chain[DELAY-1];
            end

        end
    endgenerate

endmodule