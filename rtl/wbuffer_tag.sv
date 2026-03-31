`timescale 1ns / 1ps

module wbuffer_tag #(
    parameter TAG_WIDTH = 23,
    parameter ADDR_WIDTH = 7,
    parameter TCQ = 1
)(
    // clock and reset
    input clk,
    input rst_n,
    // write tag
    input [TAG_WIDTH-1:0] tag_in,
    input [ADDR_WIDTH-1:0] wr_tag_addr,
    input wr_tag_en,
    // read tag
    input [ADDR_WIDTH-1:0] rd_tag_addr,
    output [TAG_WIDTH-1:0] tag_out,
    input rd_tag_en
);

    localparam BRAM_ADDR_WIDTH = 7;
    localparam BRAM_DATA_WIDTH = 23;

    wire [BRAM_ADDR_WIDTH-1:0] b_wr_addr;
    wire [BRAM_ADDR_WIDTH-1:0] b_rd_addr;
    wire [BRAM_DATA_WIDTH-1:0] b_wr_tag;
    wire [BRAM_DATA_WIDTH-1:0] b_rd_tag;

    assign tag_out = b_rd_tag;
    assign b_wr_addr = wr_tag_addr;
    assign b_rd_addr = rd_tag_addr;
    assign b_wr_tag = tag_in;

    wbuffer_tag_mem wbuffer_tag_mem_i (
        // read port A
        .addra(b_rd_addr),
        .clka(clk),
        .douta(b_rd_tag), // use dram addr as left handside tag
        .ena(rd_tag_en),
        .wea(1'b0),
        // write port B
        .addrb(b_wr_addr),
        .clkb(clk),
        .dinb(b_wr_tag), // use dram addr as tag
        .enb(wr_tag_en),
        .web(wr_tag_en)
    );

endmodule
