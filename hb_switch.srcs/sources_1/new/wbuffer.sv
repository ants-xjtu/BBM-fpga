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
    parameter DATA_WIDTH = 2048,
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
    output [ADDR_WIDTH:0] allocated_wbuffer_cells,
    // debug
    output [ADDR_WIDTH-1:0] d_last_free_addr
    );

    localparam BRAM_ADDR_WIDTH = 6;
    localparam BRAM_DATA_WIDTH = 2048;

    reg [BRAM_ADDR_WIDTH-1:0] b_last_free_addr; // tail of free list
    wire [BRAM_ADDR_WIDTH-1:0] b_r_addr;
    wire [BRAM_DATA_WIDTH-1:0] b_r_data; 
    wire [BRAM_ADDR_WIDTH-1:0] b_w_addr;
    wire [BRAM_DATA_WIDTH-1:0] b_w_data;
    wire [BRAM_ADDR_WIDTH-1:0] b_next_free_addr;
    wire [BRAM_ADDR_WIDTH-1:0] b_return_addr;

    reg [ADDR_WIDTH:0] cnt;

    assign r_data = b_r_data;
    assign b_r_addr = r_addr;
    assign b_w_data = w_data;
    assign b_w_addr = w_addr;
    assign next_free_addr = b_next_free_addr;
    assign b_return_addr = return_addr;

    assign allocated_wbuffer_cells = cnt;

    // debug
    assign d_last_free_addr = b_last_free_addr;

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

    wbuffer_addr_mem wbuffer_addr_mem_free_list_i (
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
