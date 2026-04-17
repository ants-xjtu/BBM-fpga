`timescale 1ns / 1ps

module check_cache #(
    parameter TAG_WIDTH = 14,
    parameter CACHE_ADDR_WIDTH = 8,
    parameter TCQ = 1
)(
    // clock and reset
    input clk,
    input rst_n,
    // left hand tag
    input [TAG_WIDTH-1:0] tag_lhs_in,
    input tag_lhs_valid_in,
    // right hand tag
    input [TAG_WIDTH-1:0] tag_rhs_in,
    input tag_rhs_valid_in,
    input [CACHE_ADDR_WIDTH-1:0] cache_addr_in,
    // check cache status
    output [CACHE_ADDR_WIDTH-1:0] cache_addr_out,
    output cache_hit,
    input check_rd,
    // start signal
    output reg running
);

    reg [TAG_WIDTH-1:0] tag_lhs_reg;
    reg tag_lhs_valid_reg;

    reg [TAG_WIDTH-1:0] tag_rhs_reg;
    reg tag_rhs_valid_reg;
    reg [CACHE_ADDR_WIDTH-1:0] cache_addr_reg;

    wire tag_valid;
    wire tag_rd;
    assign tag_valid = tag_rhs_valid_reg;
    assign tag_rd = (~tag_valid) || (check_rd);

    // output
    assign cache_addr_out = cache_addr_reg;
    assign cache_hit = tag_lhs_valid_reg & tag_rhs_valid_reg & (tag_lhs_reg == tag_rhs_reg);

    always @(posedge clk) begin
        if (~rst_n) begin
            running <= #TCQ 0;
        end
        else begin
            running <= #TCQ 1;
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            tag_lhs_valid_reg <= #TCQ 0;
            tag_rhs_valid_reg <= #TCQ 0;
        end
        else begin
            if (tag_rd) begin
                if (tag_lhs_valid_in) begin
                    tag_lhs_valid_reg <= #TCQ 1;
                    tag_lhs_reg <= #TCQ tag_lhs_in;
                end
                else begin
                    tag_lhs_valid_reg <= #TCQ 0;
                end

                if (tag_rhs_valid_in) begin
                    tag_rhs_valid_reg <= #TCQ 1;
                    tag_rhs_reg <= #TCQ tag_rhs_in;
                    cache_addr_reg <= #TCQ cache_addr_in;
                end
                else begin
                    tag_rhs_valid_reg <= #TCQ 0;
                end
            end
        end
    end

endmodule
