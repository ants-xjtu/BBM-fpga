`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07/23/2025 03:02:55 PM
// Design Name: 
// Module Name: fwft_fifo_tb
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


module fwft_fifo_tb(

    );

    parameter DATA_WIDTH = 8;
    parameter DEPTH = 8;
    parameter ADDR_WIDTH = 3;

    reg clk;
    reg rst_n;
    reg wr_en;
    reg [DATA_WIDTH-1:0] din;
    wire full;
    reg rd_en;
    wire [DATA_WIDTH-1:0] dout;
    wire empty;
    wire [ADDR_WIDTH:0] cnt;
    wire [ADDR_WIDTH-1:0] rd_ptr;
    wire [ADDR_WIDTH-1:0] wr_ptr;

    fwft_fifo #(
        .DATA_WIDTH(DATA_WIDTH),
        .DEPTH(DEPTH)
    ) fwft_fifo_i (
        .clk(clk),
        .rst_n(rst_n),
        .wr_en(wr_en),
        .din(din),
        .full(full),
        .rd_en(rd_en),
        .dout(dout),
        .empty(empty),
        .cnt(cnt),
        .head(rd_ptr),
        .tail(wr_ptr)
    );

    always begin
        clk = 1;
        #5;
        clk = 0;
        #5;
    end

    initial begin
        rst_n = 0;

        #11;
        rst_n = 1;
        wr_en = 1;
        rd_en = 0;
        din = 1;

        #10
        din = 2;

        #10
        din = 3;

        #10
        din = 4;

        #10
        wr_en = 0;
        rd_en = 1;

        #10
        rd_en = 0;

        #10
        rd_en = 1;

        #20
        rd_en = 0;

        #10
        wr_en = 1;
        din = 5;
        rd_en = 1;

        #10
        wr_en = 0;

        #10
        rd_en = 0;

        #10
        wr_en = 1;
        rd_en = 1;
        din = 6;

        #10
        din = 7;

        #10
        din = 8;

        #10
        rd_en = 0;
        wr_en = 0;
    end

endmodule
