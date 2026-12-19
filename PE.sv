// Processing element for a weight-stationary systolic array.
//
// parameter syntax isntead of variable since its fixed at compile time and will not be
// changed or be changed during run time 
//
// Every cycle:   sum_out        <= sum_in + activation_in * weight
//                activation_out <= activation_in
module pe #(
    parameter int ACTIVATION_WIDTH = 8,   // activations and weights, signed
    parameter int SUM_WIDTH        = 32   // running sum, signed
) (
    input  logic                                clk,
    input  logic                                rst_n,

    // weight load: control signal for weight
    input  logic                                load_weight,
    input  logic signed [ACTIVATION_WIDTH-1:0]  weight_in,
    output logic signed [ACTIVATION_WIDTH-1:0]  weight_out,
    


    // activation passes through with one cycle of delay per PE
    input  logic signed [ACTIVATION_WIDTH-1:0]  activation_in,
    output logic signed [ACTIVATION_WIDTH-1:0]  activation_out,

    // sum flows downward
    input  logic signed [SUM_WIDTH-1:0]         sum_in,
    output logic signed [SUM_WIDTH-1:0]         sum_out
);

    logic signed [ACTIVATION_WIDTH-1:0] weight;

    assign weight_out = weight;

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            weight         <= '0;
            activation_out <= '0;
            sum_out        <= '0;
        end else begin
            if (load_weight)
                weight <= weight_in;
            activation_out <= activation_in;
            sum_out        <= sum_in + activation_in * weight;
        end
    end

endmodule