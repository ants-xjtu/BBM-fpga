`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 05/09/2025 04:02:16 PM
// Design Name: 
// Module Name: splitter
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


module splitter #(
    parameter N = 4,
    parameter INPUT_DATA_WIDTH = 1024,
    localparam OUTPUT_DATA_WIDTH = INPUT_DATA_WIDTH / N
)(
    // data in
    input [INPUT_DATA_WIDTH-1:0] data_in,
    input valid_in,
    output rdy_in,
    // data out
    // port 0
    output [OUTPUT_DATA_WIDTH-1:0] data_out_00,
    output valid_out_00,
    input rdy_out_00,
    // port 1
    output [OUTPUT_DATA_WIDTH-1:0] data_out_01,
    output valid_out_01,
    input rdy_out_01,
    // port 2
    output [OUTPUT_DATA_WIDTH-1:0] data_out_02,
    output valid_out_02,
    input rdy_out_02,
    // port 3
    output [OUTPUT_DATA_WIDTH-1:0] data_out_03,
    output valid_out_03,
    input rdy_out_03,
    // port 4
    output [OUTPUT_DATA_WIDTH-1:0] data_out_04,
    output valid_out_04,
    input rdy_out_04,
    // port 5
    output [OUTPUT_DATA_WIDTH-1:0] data_out_05,
    output valid_out_05,
    input rdy_out_05,
    // port 6
    output [OUTPUT_DATA_WIDTH-1:0] data_out_06,
    output valid_out_06,
    input rdy_out_06,
    // port 7
    output [OUTPUT_DATA_WIDTH-1:0] data_out_07,
    output valid_out_07,
    input rdy_out_07,
    // port 8
    output [OUTPUT_DATA_WIDTH-1:0] data_out_08,
    output valid_out_08,
    input rdy_out_08,
    // port 9
    output [OUTPUT_DATA_WIDTH-1:0] data_out_09,
    output valid_out_09,
    input rdy_out_09,
    // port 10
    output [OUTPUT_DATA_WIDTH-1:0] data_out_10,
    output valid_out_10,
    input rdy_out_10,
    // port 11
    output [OUTPUT_DATA_WIDTH-1:0] data_out_11,
    output valid_out_11,
    input rdy_out_11,
    // port 12
    output [OUTPUT_DATA_WIDTH-1:0] data_out_12,
    output valid_out_12,
    input rdy_out_12,
    // port 13
    output [OUTPUT_DATA_WIDTH-1:0] data_out_13,
    output valid_out_13,
    input rdy_out_13,
    // port 14
    output [OUTPUT_DATA_WIDTH-1:0] data_out_14,
    output valid_out_14,
    input rdy_out_14,
    // port 15
    output [OUTPUT_DATA_WIDTH-1:0] data_out_15,
    output valid_out_15,
    input rdy_out_15
    );

    wire [15:0][OUTPUT_DATA_WIDTH-1:0] data_out; 
    wire [15:0] rdy_out;
    wire [15:0] valid_out;

    assign data_out_00 = data_out[0];
    assign data_out_01 = data_out[1];
    assign data_out_02 = data_out[2];
    assign data_out_03 = data_out[3];
    assign data_out_04 = data_out[4];
    assign data_out_05 = data_out[5];
    assign data_out_06 = data_out[6];
    assign data_out_07 = data_out[7];
    assign data_out_08 = data_out[8];
    assign data_out_09 = data_out[9];
    assign data_out_10 = data_out[10];
    assign data_out_11 = data_out[11];
    assign data_out_12 = data_out[12];
    assign data_out_13 = data_out[13];
    assign data_out_14 = data_out[14];
    assign data_out_15 = data_out[15];

    assign rdy_out[0] = rdy_out_00;
    assign rdy_out[1] = rdy_out_01;
    assign rdy_out[2] = rdy_out_02;
    assign rdy_out[3] = rdy_out_03;
    assign rdy_out[4] = rdy_out_04;
    assign rdy_out[5] = rdy_out_05;
    assign rdy_out[6] = rdy_out_06;
    assign rdy_out[7] = rdy_out_07;
    assign rdy_out[8] = rdy_out_08;
    assign rdy_out[9] = rdy_out_09;
    assign rdy_out[10] = rdy_out_10;
    assign rdy_out[11] = rdy_out_11;
    assign rdy_out[12] = rdy_out_12;
    assign rdy_out[13] = rdy_out_13;
    assign rdy_out[14] = rdy_out_14;
    assign rdy_out[15] = rdy_out_15;

    genvar i;
    generate
        for (i = 0; i < N; i = i + 1) begin
            assign data_out[i] = data_in[i*OUTPUT_DATA_WIDTH +: OUTPUT_DATA_WIDTH];
        end
    endgenerate

    wire [N:0] rdy_out_chain;
    assign rdy_out_chain[0] = 1'b1;

    generate
        for (i = 0; i < N; i = i + 1) begin
            assign rdy_out_chain[i+1] = rdy_out_chain[i] && rdy_out[i];
        end
    endgenerate

    assign rdy_in = rdy_out_chain[N];

    generate
        for (i = 0; i < N; i = i + 1) begin
            assign valid_out[i] = valid_in && rdy_in;
        end
    endgenerate
    
    assign valid_out_00 = valid_out[0];
    assign valid_out_01 = valid_out[1];
    assign valid_out_02 = valid_out[2];
    assign valid_out_03 = valid_out[3];
    assign valid_out_04 = valid_out[4];
    assign valid_out_05 = valid_out[5];
    assign valid_out_06 = valid_out[6];
    assign valid_out_07 = valid_out[7];
    assign valid_out_08 = valid_out[8];
    assign valid_out_09 = valid_out[9];
    assign valid_out_10 = valid_out[10];
    assign valid_out_11 = valid_out[11];
    assign valid_out_12 = valid_out[12];
    assign valid_out_13 = valid_out[13];
    assign valid_out_14 = valid_out[14];
    assign valid_out_15 = valid_out[15];

endmodule
