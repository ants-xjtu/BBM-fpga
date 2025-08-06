`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07/24/2025 10:56:46 PM
// Design Name: 
// Module Name: hbm_bucket_list
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module hbm_bucket_list #(
    parameter HBM_BUCKET_ADDR_WIDTH = 20,
    parameter TCQ = 1
)(
    // clock and reset
    input clk,
    input rst_n,
    // alloc port
    input alloc_en,
    output [HBM_BUCKET_ADDR_WIDTH-1:0] next_hbm_bucket_addr,
    // free port
    input free_en,
    input [HBM_BUCKET_ADDR_WIDTH-1:0] return_hbm_bucket_addr,
    // debug
    output [HBM_BUCKET_ADDR_WIDTH-1:0] d_hbm_bucket_addr_tail
    );

    localparam BRAM_ADDR_WIDTH = 20;

    reg [BRAM_ADDR_WIDTH-1:0] b_hbm_bucket_addr_tail;
    wire [BRAM_ADDR_WIDTH-1:0] b_next_hbm_bucket_addr;
    wire [BRAM_ADDR_WIDTH-1:0] b_return_hbm_bucket_addr;

    assign next_hbm_bucket_addr = b_next_hbm_bucket_addr;
    assign b_return_hbm_bucket_addr = return_hbm_bucket_addr;

    assign d_hbm_bucket_addr_tail = b_hbm_bucket_addr_tail;

    always @(posedge clk) begin
        if (~rst_n) begin
            b_hbm_bucket_addr_tail <= #TCQ {HBM_BUCKET_ADDR_WIDTH{1'b1}};
        end
        else begin
            if (free_en) begin
                b_hbm_bucket_addr_tail <= #TCQ b_return_hbm_bucket_addr;
            end
        end
    end

    hbm_addr_mem hbm_addr_mem_i (
        // port a
        .clka(clk),
        .addra(b_next_hbm_bucket_addr),
        .douta(b_next_hbm_bucket_addr),
        .ena(alloc_en),
        .wea(1'b0),
        // port b
        .clkb(clk),
        .addrb(b_hbm_bucket_addr_tail),
        .dinb(b_return_hbm_bucket_addr),
        .enb(free_en),
        .web(free_en)
    );
endmodule
