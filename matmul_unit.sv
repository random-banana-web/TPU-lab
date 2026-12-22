// Matmul unit: input_skew -> systolic_array -> output_deskew. Top wrapper.
// Hides the skewing from the outside. 
// Latency: 2*ARRAY_SIZE-1

module matmul_unit #(
    parameter int ARRAY_SIZE       = 4,
    parameter int ACTIVATION_WIDTH = 8,
    parameter int SUM_WIDTH        = 32
) (
    input  logic                                     clk,
    input  logic                                     rst_n,

    input  logic                                     load_weight,
    input  logic [ARRAY_SIZE*ACTIVATION_WIDTH-1:0]   weight_in,      // one weight per column
    input  logic [ARRAY_SIZE*ACTIVATION_WIDTH-1:0]   activation_in,   // one plain row of A
    output logic [ARRAY_SIZE*SUM_WIDTH-1:0]          sum_out          // one plain row of C
);

    // wires between the three blocks
    logic [ARRAY_SIZE*ACTIVATION_WIDTH-1:0] skewed_activation;
    logic [ARRAY_SIZE*SUM_WIDTH-1:0]        staggered_sum;

    input_skew #(
        .NUM_LANES  (ARRAY_SIZE),
        .DATA_WIDTH (ACTIVATION_WIDTH)
    ) u_input_skew (
        .clk      (clk),
        .rst_n    (rst_n),
        .in_data  (activation_in),
        .out_data (skewed_activation)
    );

    systolic_array #(
        .ARRAY_SIZE       (ARRAY_SIZE),
        .ACTIVATION_WIDTH (ACTIVATION_WIDTH),
        .SUM_WIDTH        (SUM_WIDTH)
    ) u_systolic_array (
        .clk           (clk),
        .rst_n         (rst_n),
        .load_weight   (load_weight),
        .weight_in     (weight_in),
        .activation_in (skewed_activation),
        .sum_out       (staggered_sum)
    );

    output_deskew #(
        .NUM_LANES  (ARRAY_SIZE),
        .DATA_WIDTH (SUM_WIDTH)
    ) u_output_deskew (
        .clk      (clk),
        .rst_n    (rst_n),
        .in_data  (staggered_sum),
        .out_data (sum_out)
    );

endmodule