// ARRAY_SIZE x ARRAY_SIZE weight-stationary systolic array
// (int8 activations/weights, int32 sums).
//
// Computes C = A * W where W (ARRAY_SIZE x ARRAY_SIZE) is held in the PEs
// and the rows of A are streamed in from the left, with row r delayed by
// r cycles (the skew is done by whoever drives the array, e.g. the
// testbench or an input_skew module).
//
// Weight load: hold load_weight high for ARRAY_SIZE cycles, presenting one
// row of W per cycle on weight_in (one weight per column), LAST row first.
// The rows shift down the columns and settle with W[r][c] in PE(r,c).
//
// Timing: A[m][r] must be driven on activation_in row r at cycle m + r.
//         C[m][c] appears on sum_out column c at cycle m + ARRAY_SIZE + c.
module systolic_array 
#(
    parameter int ARRAY_SIZE       = 4,
    parameter int ACTIVATION_WIDTH = 8,
    parameter int SUM_WIDTH        = 32
) 

(
    input  logic                                     clk,
    input  logic                                     rst_n,

    input  logic                                     load_weight, //control signal
    // one weight per column. this activation_in is the wire carrying all the weights fed into
    //the entire matrix so only one such wire as input to the matrix
    input  logic [ARRAY_SIZE*ACTIVATION_WIDTH-1:0]   weight_in,
    input  logic [ARRAY_SIZE*ACTIVATION_WIDTH-1:0]   activation_in,  // one activation per row (skewed)
    output logic [ARRAY_SIZE*SUM_WIDTH-1:0]          sum_out         // one result per column (bottom row)
);

    // Interconnect. Index [row][col] is the input side of PE(row,col); the
    // extra column/row holds the outputs of the last PE.
    logic signed [ACTIVATION_WIDTH-1:0] activation_wire [0:ARRAY_SIZE-1][0:ARRAY_SIZE]; 
    //we can also feed the data from activation_in directly to the PE but then first PE
    // will be different from the rest(special case) so we use this
    //activation_wire in between. design choice.
    logic signed [ACTIVATION_WIDTH-1:0] weight_wire     [0:ARRAY_SIZE][0:ARRAY_SIZE-1];
    //same logic as activation_wire but flipped. the direct feeding logic also applies
    logic signed [SUM_WIDTH-1:0]        sum_wire        [0:ARRAY_SIZE][0:ARRAY_SIZE-1];
    //the wires between the PEs
    genvar row, col; //compile time variable creation
    generate
        // activations start from top row 
        for (row = 0; row < ARRAY_SIZE; row++) begin 
            assign activation_wire[row][0] = activation_in[row*ACTIVATION_WIDTH +: ACTIVATION_WIDTH];
        end

        // weights start from first column. sum starts from 0.
        for (col = 0; col < ARRAY_SIZE; col++) begin 
            assign weight_wire[0][col] = weight_in[col*ACTIVATION_WIDTH +: ACTIVATION_WIDTH];
            assign sum_wire[0][col]    = '0;
        end
        //all the weights are assign to each column simultaneously in parallel.
        //same for activations for each row. 
        for (row = 0; row < ARRAY_SIZE; row++) begin : g_row
            for (col = 0; col < ARRAY_SIZE; col++) begin : g_col
                pe 
                #(
                    .ACTIVATION_WIDTH (ACTIVATION_WIDTH),
                    .SUM_WIDTH        (SUM_WIDTH)
                ) pe_instant 
                (
                    .clk            (clk),
                    .rst_n          (rst_n),
                    .load_weight    (load_weight),
                    .weight_in      (weight_wire[row][col]),
                    .weight_out     (weight_wire[row+1][col]),
                    .activation_in  (activation_wire[row][col]),
                    .activation_out (activation_wire[row][col+1]),
                    .sum_in         (sum_wire[row][col]),
                    .sum_out        (sum_wire[row+1][col])
                );
            end
        end

        // bottom edge: results
        for (col = 0; col < ARRAY_SIZE; col++) begin : g_bottom
            assign sum_out[col*SUM_WIDTH +: SUM_WIDTH] = sum_wire[ARRAY_SIZE][col];
        end
    endgenerate

endmodule