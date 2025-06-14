`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 05/10/2025 12:55:07 PM
// Design Name: 
// Module Name: aggregator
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


module aggregator #(
    parameter N = 4,
    parameter INPUT_DATA_WIDTH = 256,
    localparam OUTPUT_DATA_WIDTH = INPUT_DATA_WIDTH * N
)(
    // data out
    output [OUTPUT_DATA_WIDTH-1:0] data_out,
    output valid_out,
    input rdy_out,
    // data in
    // port 0
    input [INPUT_DATA_WIDTH-1:0] data_in_00,
    input valid_in_00,
    output rdy_in_00,
    // port 1
    input [INPUT_DATA_WIDTH-1:0] data_in_01,
    input valid_in_01,
    output rdy_in_01,
    // port 2
    input [INPUT_DATA_WIDTH-1:0] data_in_02,
    input valid_in_02,
    output rdy_in_02,
    // port 3
    input [INPUT_DATA_WIDTH-1:0] data_in_03,
    input valid_in_03,
    output rdy_in_03,
    // port 4
    input [INPUT_DATA_WIDTH-1:0] data_in_04,
    input valid_in_04,
    output rdy_in_04,
    // port 5
    input [INPUT_DATA_WIDTH-1:0] data_in_05,
    input valid_in_05,
    output rdy_in_05,
    // port 6
    input [INPUT_DATA_WIDTH-1:0] data_in_06,
    input valid_in_06,
    output rdy_in_06,
    // port 7
    input [INPUT_DATA_WIDTH-1:0] data_in_07,
    input valid_in_07,
    output rdy_in_07,
    // port 8
    input [INPUT_DATA_WIDTH-1:0] data_in_08,
    input valid_in_08,
    output rdy_in_08,
    // port 9
    input [INPUT_DATA_WIDTH-1:0] data_in_09,
    input valid_in_09,
    output rdy_in_09,
    // port 10
    input [INPUT_DATA_WIDTH-1:0] data_in_10,
    input valid_in_10,
    output rdy_in_10,
    // port 11
    input [INPUT_DATA_WIDTH-1:0] data_in_11,
    input valid_in_11,
    output rdy_in_11,
    // port 12
    input [INPUT_DATA_WIDTH-1:0] data_in_12,
    input valid_in_12,
    output rdy_in_12,
    // port 13
    input [INPUT_DATA_WIDTH-1:0] data_in_13,
    input valid_in_13,
    output rdy_in_13,
    // port 14
    input [INPUT_DATA_WIDTH-1:0] data_in_14,
    input valid_in_14,
    output rdy_in_14,
    // port 15
    input [INPUT_DATA_WIDTH-1:0] data_in_15,
    input valid_in_15,
    output rdy_in_15
    );

    wire [15:0][INPUT_DATA_WIDTH-1:0] data_in;
    wire [15:0] valid_in;
    wire [15:0] rdy_in;

    assign data_in[0] = data_in_00;
    assign data_in[1] = data_in_01;
    assign data_in[2] = data_in_02;
    assign data_in[3] = data_in_03;
    assign data_in[4] = data_in_04;
    assign data_in[5] = data_in_05;
    assign data_in[6] = data_in_06;
    assign data_in[7] = data_in_07;
    assign data_in[8] = data_in_08;
    assign data_in[9] = data_in_09;
    assign data_in[10] = data_in_10;
    assign data_in[11] = data_in_11;
    assign data_in[12] = data_in_12;
    assign data_in[13] = data_in_13;
    assign data_in[14] = data_in_14;
    assign data_in[15] = data_in_15;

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

    wire [N:0] valid_in_chain;
    assign valid_in_chain[0] = 1'b1;

    genvar i;
    generate
        for (i = 0; i < N; i = i + 1) begin
            assign valid_in_chain[i + 1] = valid_in_chain[i] && valid_in[i];
        end
    endgenerate

    assign valid_out = valid_in_chain[N];

    generate
        for (i = 0; i < N; i = i + 1) begin
            assign data_out[i*INPUT_DATA_WIDTH +: INPUT_DATA_WIDTH] = data_in[i];
        end
    endgenerate

    generate
        for (i = 0; i < N; i = i + 1) begin
            assign rdy_in[i] = valid_out && rdy_out;
        end
    endgenerate

endmodule
