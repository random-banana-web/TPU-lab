// Input skew: lane i of the bus is delayed by i clock cycles.
// Lane 0 is a plain wire, lane 1 passes through one register, lane 2
// through two, and so on. Feeds the systolic array's activation_in so
// that row r sees its data r cycles late.
module input_skew #(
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

            if (lane == 0) begin : g_no_delay
                assign out_data[lane*DATA_WIDTH +: DATA_WIDTH] = in_data[lane*DATA_WIDTH +: DATA_WIDTH];

            end else begin : g_delay
                // chain of `lane` registers; stage 0 samples the input
                logic [DATA_WIDTH-1:0] delay_chain [0:lane-1];

                always_ff @(posedge clk) begin
                    if (!rst_n) begin
                        for (int stage = 0; stage < lane; stage++)
                            delay_chain[stage] <= '0;
                    end else begin
                        delay_chain[0] <= in_data[lane*DATA_WIDTH +: DATA_WIDTH];
                        for (int stage = 1; stage < lane; stage++)
                            delay_chain[stage] <= delay_chain[stage-1];
                    end
                end

                assign out_data[lane*DATA_WIDTH +: DATA_WIDTH] = delay_chain[lane-1];
            end

        end
    endgenerate

endmodule