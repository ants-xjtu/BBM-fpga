`timescale 1ns / 1ps

module dram_bucket_meta #(
    parameter PREFETCH_ADDR_WIDTH = 9,
    parameter BATCH_SIZE = 16,
    parameter DRAM_BUCKET_ADDR_WIDTH = 14,
    parameter TCQ = 1,
    localparam DRAM_META_WIDTH = PREFETCH_ADDR_WIDTH
)(
    // clock and reset
    input clk,
    input rst_n,
    // meta in
    input [PREFETCH_ADDR_WIDTH*BATCH_SIZE-1:0] dram_meta_in,
    input [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_bucket_addr_wr,
    input dram_meta_wr_en,
    // meta out
    output [PREFETCH_ADDR_WIDTH*BATCH_SIZE-1:0] dram_meta_out,
    input dram_meta_rd_en,
    input [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_bucket_addr_rd,
    // start
    output reg running
);

    localparam BRAM_ADDR_WIDTH = 14;
    localparam BRAM_DATA_WIDTH = 144;

    wire b_w_en;
    wire [BRAM_ADDR_WIDTH-1:0] b_w_addr;
    wire [BRAM_DATA_WIDTH-1:0] b_w_data;
    wire b_r_en;
    wire [BRAM_ADDR_WIDTH-1:0] b_r_addr;
    wire [BRAM_DATA_WIDTH-1:0] b_r_data;

    assign b_w_en = dram_meta_wr_en;
    assign b_w_addr = dram_bucket_addr_wr;
    assign b_w_data = dram_meta_in;

    assign b_r_en = dram_meta_rd_en;
    assign b_r_addr = dram_bucket_addr_rd;
    assign dram_meta_out = b_r_data;

    dram_bucket_meta_mem dram_bucket_meta_mem_i (
        // read port A
        .clka(clk),
        .addra(b_r_addr),
        .douta(b_r_data),
        .ena(b_r_en),
        .wea(1'b0),
        // write port B
        .addrb(b_w_addr),
        .clkb(clk),
        .dinb(b_w_data),
        .enb(b_w_en),
        .web(b_w_en)
    );

    always @(posedge clk) begin
        if (~rst_n) begin
            running <= #TCQ 0;
        end
        else begin
            running <= #TCQ 1;
        end
    end
    
endmodule