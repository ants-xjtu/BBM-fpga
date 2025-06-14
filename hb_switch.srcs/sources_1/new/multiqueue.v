`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 05/07/2025 11:26:53 AM
// Design Name: 
// Module Name: multiqueue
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


module multiqueue(
    input clk,
    input rst,
    output [6:0] cnt,
    input [31:0] din_0,
    input wr_en_0,
    output full_0,
    output [31:0] dout_0,
    input rd_en_0,
    output empty_0,
    output [4:0] cnt_0,
    input [31:0] din_1,
    input wr_en_1,
    output full_1,
    output [31:0] dout_1,
    input rd_en_1,
    output empty_1,
    output [4:0] cnt_1,
    input [31:0] din_2,
    input wr_en_2,
    output full_2,
    output [31:0] dout_2,
    input rd_en_2,
    output empty_2,
    output [4:0] cnt_2,
    input [31:0] din_3,
    input wr_en_3,
    output full_3,
    output [31:0] dout_3,
    input rd_en_3,
    output empty_3,
    output [4:0] cnt_3
    );

    assign cnt = cnt_0 + cnt_1 + cnt_2 + cnt_3;

    fifo_generator_0 fifo_0 (
        .clk(clk),
        .srst(rst),
        .wr_en(wr_en_0),
        .din(din_0),
        .full(full_0),
        .rd_en(rd_en_0),
        .dout(dout_0),
        .empty(empty_0),
        .data_count(cnt_0)
    );
    
    fifo_generator_0 fifo_1 (
        .clk(clk),
        .srst(rst),
        .wr_en(wr_en_1),
        .din(din_1),
        .full(full_1),
        .rd_en(rd_en_1),
        .dout(dout_1),
        .empty(empty_1),
        .data_count(cnt_1)
    );

    fifo_generator_0 fifo_2 (
        .clk(clk),
        .srst(rst),
        .wr_en(wr_en_2),
        .din(din_2),
        .full(full_2),
        .rd_en(rd_en_2),
        .dout(dout_2),
        .empty(empty_2),
        .data_count(cnt_2)
    );

    fifo_generator_0 fifo_3 (
        .clk(clk),
        .srst(rst),
        .wr_en(wr_en_3),
        .din(din_3),
        .full(full_3),
        .rd_en(rd_en_3),
        .dout(dout_3),
        .empty(empty_3),
        .data_count(cnt_3)
    );

endmodule
