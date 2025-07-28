`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07/24/2025 06:55:12 PM
// Design Name: 
// Module Name: prefetch_shared_mem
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


module prefetch_shared_mem #(
    parameter DATA_WIDTH = 2048,
    parameter ADDR_WIDTH = 8,
    parameter TCQ = 1    
)(
    // clk
    input clk,
    input rst_n,
    // read port
    input rd_en,
    input [ADDR_WIDTH-1:0] r_addr,
    output [DATA_WIDTH-1:0] r_data,
    // write port
    input wr_en,
    input [ADDR_WIDTH-1:0] w_addr,
    input [DATA_WIDTH-1:0] w_data,
    // allocate port
    output [ADDR_WIDTH-1:0] next_free_addr,
    input alloc_en,
    // free port
    input [ADDR_WIDTH-1:0] return_addr,
    input free_en,
    output [ADDR_WIDTH-1:0] next_allocated_addr,
    // debug
    output [ADDR_WIDTH-1:0] d_last_free_addr
    );

    // reg [ADDR_WIDTH-1:0] first_free_addr; // head of free list
    reg [ADDR_WIDTH-1:0] last_free_addr; // tail of free list

    assign d_last_free_addr = last_free_addr;

    prefetch_cell_mem prefetch_cell_mem_i (
        // read port A
        .addra(r_addr),
        .clka(clk),
        .douta(r_data),
        .ena(rd_en),
        .wea(0),
        // write port B
        .addrb(w_addr),
        .clkb(clk),
        .dinb(w_data),
        .enb(wr_en),
        .web(wr_en)
    );

    prefetch_addr_mem prefetch_addr_mem_free_list_i (
        // read port A
        .addra(next_free_addr),
        .clka(clk),
        .douta(next_free_addr),
        .ena(alloc_en),
        .wea(0),
        // write port B
        .addrb(last_free_addr),
        .clkb(clk),
        .dinb(return_addr),
        .enb(free_en),
        .web(free_en)
    );

    prefetch_addr_mem prefetch_addr_mem_allocate_list_i (
        // read port A
        .addra(return_addr),
        .clka(clk),
        .douta(next_allocated_addr),
        .ena(free_en),
        .wea(0),
        // write port B, mirror to free list
        .addrb(last_free_addr),
        .clkb(clk),
        .dinb(return_addr),
        .enb(free_en),
        .web(free_en)
    );

    // state machine
    always @(posedge clk) begin
        if (~rst_n) begin
            // first_free_addr <= #TCQ 0;
            last_free_addr <= #TCQ ~0;
        end 
        else begin
            if (free_en) begin
                last_free_addr <= #TCQ return_addr;
            end
        end
    end
endmodule
