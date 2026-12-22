`timescale 1ns / 1ps

module prbs #(
    parameter PRBS_WIDTH = 23,
    parameter POLY_TAP0 = 18,
    parameter POLY_TAP1 = 23,
    parameter SEED = 23'h7FFFFF
) (
    // lock and reset
    input clk,
    input rst_n,
    // seed and output
    input [PRBS_WIDTH-1:0] prbs_seed,
    input prbs_load_seed,
    input prbs_en,
    output [PRBS_WIDTH-1:0] prbs_out
);
    
    reg [PRBS_WIDTH-1:0] prbs_reg = SEED;
    wire fb;

    assign fb = prbs_reg[POLY_TAP0-1] ^ prbs_reg[POLY_TAP1-1];

    always @(posedge clk) begin
        if (prbs_load_seed) begin
            prbs_reg <= (prbs_seed == 0) ? SEED : prbs_seed;
        end
        else if (prbs_en) begin
            prbs_reg <= {prbs_reg[PRBS_WIDTH-2:0], fb};     
        end
    end

    assign prbs_out = prbs_reg;

endmodule
