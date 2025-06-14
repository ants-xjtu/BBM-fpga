`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 06/11/2025 04:52:37 PM
// Design Name: 
// Module Name: shared_buffer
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


module shared_buffer #(
    parameter DATA_WIDTH = 2048,
    parameter ADDR_WIDTH = 14 // number of cells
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
    output [ADDR_WIDTH-1:0] next_allocated_addr
    );

    wire [ADDR_WIDTH-1:0] first_free_addr; // head of free list
    reg [ADDR_WIDTH-1:0] last_free_addr; // tail of free list

    // output logic
    assign next_free_addr = first_free_addr;

    cell_memory_t cell_mem(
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

    address_list_memory_t free_list(
        // read port A
        .addra(first_free_addr),
        .clka(clk),
        .douta(first_free_addr),
        .ena(alloc_en),
        .wea(0),
        // write port B
        .addrb(last_free_addr),
        .clkb(clk),
        .dinb(return_addr),
        .enb(free_en),
        .web(free_en)
    );

    address_list_memory_t allocate_list(
        // read port A
        .addra(r_addr),
        .clka(clk),
        .douta(next_allocated_addr),
        .ena(rd_en),
        .wea(0),
        // write port B
        .addrb(last_free_addr),
        .clkb(clk),
        .dinb(return_addr),
        .enb(free_en),
        .web(free_en)
    );

    // state machine
    always @(posedge clk) begin
        if (~rst_n) begin
            
        end else begin
            if (free_en) begin
                last_free_addr <= return_addr;
            end
        end
    end

endmodule
