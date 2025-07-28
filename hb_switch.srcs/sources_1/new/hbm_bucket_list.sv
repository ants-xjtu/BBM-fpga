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
    input [HBM_BUCKET_ADDR_WIDTH-1:0] return_hbm_bucket_addr
    );

    reg [HBM_BUCKET_ADDR_WIDTH-1:0] hbm_bucket_addr_tail;

    always @(posedge clk) begin
        if (~rst_n) begin
            hbm_bucket_addr_tail <= #TCQ ~0;
        end
        else begin
            if (free_en) begin
                hbm_bucket_addr_tail <= #TCQ return_hbm_bucket_addr;
            end
        end
    end

    hbm_addr_mem hbm_addr_mem_i (
        // port a
        .clka(clk),
        .addra(next_hbm_bucket_addr),
        .douta(next_hbm_bucket_addr),
        .ena(alloc_en),
        // port b
        .clkb(clk),
        .addrb(hbm_bucket_addr_tail),
        .dinb(return_hbm_bucket_addr),
        .enb(free_en),
        .web(free_en)
    );
endmodule
