`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 05/07/2025 11:50:39 AM
// Design Name: 
// Module Name: multiqueue_tb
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


module multiqueue_tb(

    );

    reg clk;
    reg rst;
    wire [6:0] cnt;
    wire [4:0] cnt_0;
    wire [4:0] cnt_1;
    wire [4:0] cnt_2;
    wire [4:0] cnt_3;
    reg [31:0] din;
    wire [31:0] din_0;
    wire [31:0] din_1;
    wire [31:0] din_2;
    wire [31:0] din_3;
    reg wr_en_0;
    reg wr_en_1;
    reg wr_en_2;
    reg wr_en_3;
    reg rd_en_0;
    reg rd_en_1;
    reg rd_en_2;
    reg rd_en_3;
    wire empty_0;
    wire empty_1;
    wire empty_2;
    wire empty_3;
    wire full_0;
    wire full_1;
    wire full_2;
    wire full_3;
    wire [31:0] dout_0;
    wire [31:0] dout_1;
    wire [31:0] dout_2;
    wire [31:0] dout_3;

    assign din_0 = din;
    assign din_1 = din;
    assign din_2 = din;
    assign din_3 = din;

    multiqueue uut (
        .clk(clk),
        .rst(rst),
        .cnt(cnt),
        .din_0(din_0),
        .wr_en_0(wr_en_0), 
        .full_0(full_0),
        .dout_0(dout_0),
        .rd_en_0(rd_en_0),
        .empty_0(empty_0),
        .cnt_0(cnt_0),
        .din_1(din_1),
        .wr_en_1(wr_en_1), 
        .full_1(full_1),
        .dout_1(dout_1),
        .rd_en_1(rd_en_1),
        .empty_1(empty_1),
        .cnt_1(cnt_1),
        .din_2(din_2),
        .wr_en_2(wr_en_2), 
        .full_2(full_2),
        .dout_2(dout_2),
        .rd_en_2(rd_en_2),
        .empty_2(empty_2),
        .cnt_2(cnt_2),
        .din_3(din_3),
        .wr_en_3(wr_en_3), 
        .full_3(full_3),
        .dout_3(dout_3),
        .rd_en_3(rd_en_3),
        .empty_3(empty_3),
        .cnt_3(cnt_3)
    );

    always begin
        clk = 1;
        #5;
        clk = 0;
        #5;
    end

    initial begin
        din = 32'h0;
        rd_en_0 = 0;
        rd_en_1 = 0;
        rd_en_2 = 0;
        rd_en_3 = 0;
        wr_en_0 = 0;
        wr_en_1 = 0;
        wr_en_2 = 0;
        wr_en_3 = 0;
        rst = 1;
        #11;
        rst = 0;

        #10;
        wr_en_0 = 1;
        din = din + 1;
        #10;
        din = din + 1;
        wr_en_0 = 0;
        wr_en_1 = 1;
        #10;
        din = din + 1;
        wr_en_1 = 0;
        wr_en_2 = 1;
        #10;
        din = din + 1;
        wr_en_2 = 0;
        wr_en_3 = 1;
        #10;
        din = din + 1;
        wr_en_3 = 0;
        wr_en_0 = 1;
        #10;
        din = din + 1;
        wr_en_0 = 0;
        wr_en_1 = 1;
        #10
        din = din + 1;
        wr_en_1 = 0;
        wr_en_2 = 1;
        #10;
        din = din + 1;
        wr_en_2 = 0;
        wr_en_3 = 1;
        #10;
        din = din + 1;
        wr_en_3 = 0;

        #10;
        rd_en_0 = 1;
        #10;
        rd_en_0 = 0;
        
        #10;
        rd_en_1 = 1;
        rd_en_3 = 1;
        #10;
        rd_en_1 = 0;
        rd_en_3 = 0;

        #10;
        wr_en_2 = 1;
        rd_en_1 = 1;
        rd_en_2 = 1;
        #10;
        wr_en_2 = 0;
        rd_en_1 = 0;
        rd_en_2 = 0;

    end

endmodule
