`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07/29/2025 11:37:37 AM
// Design Name: 
// Module Name: wbuffer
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


module wbuffer #(
    parameter DATA_WIDTH = 2071,
    parameter ADDR_WIDTH = 6,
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
    // cnt
    output [ADDR_WIDTH:0] allocated_wbuffer_cells 
    );

    reg [ADDR_WIDTH-1:0] last_free_addr; // tail of free list
    reg [ADDR_WIDTH:0] cnt;

    assign allocated_wbuffer_cells = cnt;

    always @(posedge clk) begin
        if (~rst_n) begin
            cnt <= #TCQ 0;
        end
        begin
            if (alloc_en && ~free_en) begin
                cnt <= #TCQ cnt + 1;
            end
            if (~alloc_en && free_en) begin
                cnt <= #TCQ cnt - 1;
            end
        end
    end

    wbuffer_data_mem wbuffer_data_mem_i (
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

    wbuffer_addr_mem wbuffer_addr_mem_free_list_i (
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
