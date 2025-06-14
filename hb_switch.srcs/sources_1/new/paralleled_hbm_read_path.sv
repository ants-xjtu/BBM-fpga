`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 05/08/2025 01:31:22 PM
// Design Name: 
// Module Name: paralleled_hbm_read_path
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


module paralleled_hbm_read_path #(
    parameter N = 4, // number of ports
    parameter INPUT_DATA_WIDTH = 256,
    parameter OUTPUT_DATA_WIDTH = 1024
)(
    // clock and reset
    input clk,
    input rst_n,
    // data out
    output [OUTPUT_DATA_WIDTH-1:0] rdata_out,
    output valid_out,
    input rdy_out,
    // data in
    // port 0
    input [INPUT_DATA_WIDTH-1:0] rdata_in_00,
    input valid_in_00,
    output rdy_in_00,
     // port 1
    input [INPUT_DATA_WIDTH-1:0] rdata_in_01,
    input valid_in_01,
    output rdy_in_01,
    // port 2
    input [INPUT_DATA_WIDTH-1:0] rdata_in_02,
    input valid_in_02,
    output rdy_in_02,
    // port 3
    input [INPUT_DATA_WIDTH-1:0] rdata_in_03,
    input valid_in_03,
    output rdy_in_03,
    // port 4
    input [INPUT_DATA_WIDTH-1:0] rdata_in_04,
    input valid_in_04,
    output rdy_in_04,
    // port 5
    input [INPUT_DATA_WIDTH-1:0] rdata_in_05,
    input valid_in_05,
    output rdy_in_05,
    // port 6
    input [INPUT_DATA_WIDTH-1:0] rdata_in_06,
    input valid_in_06,
    output rdy_in_06,
    // port 7
    input [INPUT_DATA_WIDTH-1:0] rdata_in_07,
    input valid_in_07,
    output rdy_in_07,
    // port 8
    input [INPUT_DATA_WIDTH-1:0] rdata_in_08,
    input valid_in_08,
    output rdy_in_08,
    // port 9
    input [INPUT_DATA_WIDTH-1:0] rdata_in_09,
    input valid_in_09,
    output rdy_in_09,
    // port 10
    input [INPUT_DATA_WIDTH-1:0] rdata_in_10,
    input valid_in_10,
    output rdy_in_10,
    // port 11
    input [INPUT_DATA_WIDTH-1:0] rdata_in_11,
    input valid_in_11,
    output rdy_in_11,
    // port 12
    input [INPUT_DATA_WIDTH-1:0] rdata_in_12,
    input valid_in_12,
    output rdy_in_12,
    // port 13
    input [INPUT_DATA_WIDTH-1:0] rdata_in_13,
    input valid_in_13,
    output rdy_in_13,
    // port 14
    input [INPUT_DATA_WIDTH-1:0] rdata_in_14,
    input valid_in_14,
    output rdy_in_14,
    // port 15
    input [INPUT_DATA_WIDTH-1:0] rdata_in_15,
    input valid_in_15,
    output rdy_in_15
    );

    wire [15:0] rd_en;
    wire [15:0] wr_en;
    wire [15:0][INPUT_DATA_WIDTH-1:0] din;
    wire [15:0][INPUT_DATA_WIDTH-1:0] dout;
    wire [15:0] full;
    wire [15:0] empty;

    wire [15:0][INPUT_DATA_WIDTH-1:0] rdata_in;
    wire [15:0] valid_in;
    wire [15:0] rdy_in;

    assign rdata_in[0] = rdata_in_00;
    assign rdata_in[1] = rdata_in_01;
    assign rdata_in[2] = rdata_in_02;
    assign rdata_in[3] = rdata_in_03;
    assign rdata_in[4] = rdata_in_04;
    assign rdata_in[5] = rdata_in_05;
    assign rdata_in[6] = rdata_in_06;
    assign rdata_in[7] = rdata_in_07;
    assign rdata_in[8] = rdata_in_08;
    assign rdata_in[9] = rdata_in_09;
    assign rdata_in[10] = rdata_in_10;
    assign rdata_in[11] = rdata_in_11;
    assign rdata_in[12] = rdata_in_12;
    assign rdata_in[13] = rdata_in_13;
    assign rdata_in[14] = rdata_in_14;
    assign rdata_in[15] = rdata_in_15;

    assign valid_in[0] = valid_in_00;
    assign valid_in[1] = valid_in_01;
    assign valid_in[2] = valid_in_02;
    assign valid_in[3] = valid_in_03;
    assign valid_in[4] = valid_in_04;
    assign valid_in[5] = valid_in_05;
    assign valid_in[6] = valid_in_06;
    assign valid_in[7] = valid_in_07;
    assign valid_in[8] = valid_in_08;
    assign valid_in[9] = valid_in_09;
    assign valid_in[10] = valid_in_10;
    assign valid_in[11] = valid_in_11;
    assign valid_in[12] = valid_in_12;
    assign valid_in[13] = valid_in_13;
    assign valid_in[14] = valid_in_14;
    assign valid_in[15] = valid_in_15;

    assign rdy_in_00 = rdy_in[0];
    assign rdy_in_01 = rdy_in[1];
    assign rdy_in_02 = rdy_in[2];
    assign rdy_in_03 = rdy_in[3];
    assign rdy_in_04 = rdy_in[4];
    assign rdy_in_05 = rdy_in[5];
    assign rdy_in_06 = rdy_in[6];
    assign rdy_in_07 = rdy_in[7];
    assign rdy_in_08 = rdy_in[8];
    assign rdy_in_09 = rdy_in[9];
    assign rdy_in_10 = rdy_in[10];
    assign rdy_in_11 = rdy_in[11];
    assign rdy_in_12 = rdy_in[12];
    assign rdy_in_13 = rdy_in[13];
    assign rdy_in_14 = rdy_in[14];
    assign rdy_in_15 = rdy_in[15];

    genvar i;
    generate
        for (i = 0; i < N; i = i + 1) begin
            assign rdy_in[i] = ~full[i];
            assign wr_en[i] = valid_in[i];
        end
    endgenerate

    generate
        for (i = 0; i < N; i = i + 1) begin : rqueue_block
            read_queue_t rqueue (
                .clk(clk),
                .srst(~rst_n),
                .rd_en(rd_en[i] && ~empty[i]),
                .dout(dout[i]),
                .empty(empty[i]),
                .wr_en(wr_en[i] && ~full[i]),
                .din(rdata_in[i]),
                .full(full[i])
            );
        end
    endgenerate

    aggregator #(
        .N(N),
        .INPUT_DATA_WIDTH(INPUT_DATA_WIDTH)
    ) agg (
        .data_out(rdata_out),
        .valid_out(valid_out),
        .rdy_out(rdy_out),
        .data_in_00(dout[0]),
        .valid_in_00(~empty[0]),
        .rdy_in_00(rd_en[0]),
        .data_in_01(dout[1]),
        .valid_in_01(~empty[1]),
        .rdy_in_01(rd_en[1]),
        .data_in_02(dout[2]),
        .valid_in_02(~empty[2]),
        .rdy_in_02(rd_en[2]),
        .data_in_03(dout[3]),
        .valid_in_03(~empty[3]),
        .rdy_in_03(rd_en[3]),
        .data_in_04(dout[4]),
        .valid_in_04(~empty[4]),
        .rdy_in_04(rd_en[4]),
        .data_in_05(dout[5]),
        .valid_in_05(~empty[5]),
        .rdy_in_05(rd_en[5]),
        .data_in_06(dout[6]),
        .valid_in_06(~empty[6]),
        .rdy_in_06(rd_en[6]),
        .data_in_07(dout[7]),
        .valid_in_07(~empty[7]),
        .rdy_in_07(rd_en[7]),
        .data_in_08(dout[8]),
        .valid_in_08(~empty[8]),
        .rdy_in_08(rd_en[8]),
        .data_in_09(dout[9]),
        .valid_in_09(~empty[9]),
        .rdy_in_09(rd_en[9]),
        .data_in_10(dout[10]),
        .valid_in_10(~empty[10]),
        .rdy_in_10(rd_en[10]),
        .data_in_11(dout[11]),
        .valid_in_11(~empty[11]),
        .rdy_in_11(rd_en[11]),
        .data_in_12(dout[12]),
        .valid_in_12(~empty[12]),
        .rdy_in_12(rd_en[12]),
        .data_in_13(dout[13]),
        .valid_in_13(~empty[13]),
        .rdy_in_13(rd_en[13]),
        .data_in_14(dout[14]),
        .valid_in_14(~empty[14]),
        .rdy_in_14(rd_en[14]),
        .data_in_15(dout[15]),
        .valid_in_15(~empty[15]),
        .rdy_in_15(rd_en[15])
    );

endmodule