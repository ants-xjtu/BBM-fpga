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

    localparam BRAM_ADDR_WIDTH = 8;
    localparam BRAM_DATA_WIDTH = 2048;

    reg [BRAM_ADDR_WIDTH-1:0] b_last_free_addr; // tail of free list
    wire [BRAM_ADDR_WIDTH-1:0] b_next_free_addr;
    wire [BRAM_ADDR_WIDTH-1:0] b_return_addr;
    wire [BRAM_ADDR_WIDTH-1:0] b_next_allocated_addr;
    wire [BRAM_ADDR_WIDTH-1:0] b_r_addr;
    wire [BRAM_DATA_WIDTH-1:0] b_r_data;
    wire [BRAM_ADDR_WIDTH-1:0] b_w_addr;
    wire [BRAM_DATA_WIDTH-1:0] b_w_data;

    assign b_r_addr = r_addr;
    assign r_data = b_r_data;
    assign b_w_addr = w_addr;
    assign b_w_data = w_data;
    assign next_free_addr = b_next_free_addr;
    assign b_return_addr = return_addr;
    assign next_allocated_addr = b_next_allocated_addr;

    // debug
    assign d_last_free_addr = b_last_free_addr;

    prefetch_cell_mem prefetch_cell_mem_i (
        // read port A
        .addra(b_r_addr),
        .clka(clk),
        .douta(b_r_data),
        .ena(rd_en),
        .wea(1'b0),
        // write port B
        .addrb(b_w_addr),
        .clkb(clk),
        .dinb(b_w_data),
        .enb(wr_en),
        .web(wr_en)
    );

    prefetch_addr_mem prefetch_addr_mem_free_list_i (
        // read port A
        .addra(b_next_free_addr),
        .clka(clk),
        .douta(b_next_free_addr),
        .ena(alloc_en),
        .wea(1'b0),
        // write port B
        .addrb(b_last_free_addr),
        .clkb(clk),
        .dinb(b_return_addr),
        .enb(free_en),
        .web(free_en)
    );

    prefetch_addr_mem prefetch_addr_mem_allocate_list_i (
        // read port A
        .addra(b_return_addr),
        .clka(clk),
        .douta(b_next_allocated_addr),
        .ena(free_en),
        .wea(1'b0),
        // write port B, mirror to free list
        .addrb(b_last_free_addr),
        .clkb(clk),
        .dinb(b_return_addr),
        .enb(free_en),
        .web(free_en)
    );

    // state machine
    always @(posedge clk) begin
        if (~rst_n) begin
            b_last_free_addr <= #TCQ {ADDR_WIDTH{1'b1}};
        end 
        else begin
            if (free_en) begin
                b_last_free_addr <= #TCQ b_return_addr;
            end
        end
    end
endmodule
