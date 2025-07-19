`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07/20/2025 12:40:13 AM
// Design Name: 
// Module Name: hbm_free_list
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


module hbm_free_list #(
    parameter HBM_ADDR_WIDTH = 20,
    parameter TCQ = 1
)(
    // clock and reset
    input clk,
    input rst_n,
    // alloc port
    input alloc,
    output [HBM_ADDR_WIDTH-1:0] next_hbm_addr,
    // free port
    input free,
    input [HBM_ADDR_WIDTH-1:0] free_hbm_addr
    );

    reg [HBM_ADDR_WIDTH-1:0] hbm_addr_tail;

    always @(posedge clk) begin
        if (~rst_n) begin
            hbm_addr_tail <= #TCQ ~0;
        end
        else begin
            if (free) begin
                hbm_addr_tail <= #TCQ free_hbm_addr;
            end
        end
    end

    hbm_free_list_mem hbm_free_list_mem_i (
        // port a
        .clka(clk),
        // .rsta(~rst_n),
        .addra(next_hbm_addr),
        .douta(next_hbm_addr),
        .ena(alloc),
        // port b
        .clkb(clk),
        // .rstb(~rst_n),
        .addrb(hbm_addr_tail),
        .dinb(free_hbm_addr),
        .enb(free),
        .web(free)
    );

endmodule
