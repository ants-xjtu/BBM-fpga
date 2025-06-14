`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 05/10/2025 03:41:47 PM
// Design Name: 
// Module Name: aggregator_tb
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


module aggregator_tb(

    );

    parameter N = 4;
    parameter INPUT_DATA_WIDTH = 8;
    parameter OUTPUT_DATA_WIDTH = INPUT_DATA_WIDTH * N;

    reg [INPUT_DATA_WIDTH-1:0] data_in_00;
    reg [INPUT_DATA_WIDTH-1:0] data_in_01;
    reg [INPUT_DATA_WIDTH-1:0] data_in_02;
    reg [INPUT_DATA_WIDTH-1:0] data_in_03;
    reg [INPUT_DATA_WIDTH-1:0] data_in_04;
    reg [INPUT_DATA_WIDTH-1:0] data_in_05;
    reg [INPUT_DATA_WIDTH-1:0] data_in_06;
    reg [INPUT_DATA_WIDTH-1:0] data_in_07;
    reg [INPUT_DATA_WIDTH-1:0] data_in_08;
    reg [INPUT_DATA_WIDTH-1:0] data_in_09;
    reg [INPUT_DATA_WIDTH-1:0] data_in_10;
    reg [INPUT_DATA_WIDTH-1:0] data_in_11;
    reg [INPUT_DATA_WIDTH-1:0] data_in_12;
    reg [INPUT_DATA_WIDTH-1:0] data_in_13;
    reg [INPUT_DATA_WIDTH-1:0] data_in_14;
    reg [INPUT_DATA_WIDTH-1:0] data_in_15;

    reg valid_in_00;
    reg valid_in_01;
    reg valid_in_02;
    reg valid_in_03;
    reg valid_in_04;
    reg valid_in_05;
    reg valid_in_06;
    reg valid_in_07;
    reg valid_in_08;
    reg valid_in_09;
    reg valid_in_10;
    reg valid_in_11;
    reg valid_in_12;
    reg valid_in_13;
    reg valid_in_14;
    reg valid_in_15;

    wire rdy_in_00;
    wire rdy_in_01;
    wire rdy_in_02;
    wire rdy_in_03;
    wire rdy_in_04;
    wire rdy_in_05;
    wire rdy_in_06;
    wire rdy_in_07;
    wire rdy_in_08;
    wire rdy_in_09;
    wire rdy_in_10;
    wire rdy_in_11;
    wire rdy_in_12;
    wire rdy_in_13;
    wire rdy_in_14;
    wire rdy_in_15;

    reg rdy_out;
    wire [OUTPUT_DATA_WIDTH-1:0] data_out;
    wire valid_out;

    aggregator #(
        .N(N),
        .INPUT_DATA_WIDTH(INPUT_DATA_WIDTH)
    ) uut (
        .data_out(data_out),
        .valid_out(valid_out),
        .rdy_out(rdy_out),
        .data_in_00(data_in_00),
        .valid_in_00(valid_in_00),
        .rdy_in_00(rdy_in_00),
        .data_in_01(data_in_01),
        .valid_in_01(valid_in_01),
        .rdy_in_01(rdy_in_01),
        .data_in_02(data_in_02),
        .valid_in_02(valid_in_02),
        .rdy_in_02(rdy_in_02),
        .data_in_03(data_in_03),
        .valid_in_03(valid_in_03),
        .rdy_in_03(rdy_in_03),
        .data_in_04(data_in_04),
        .valid_in_04(valid_in_04),
        .rdy_in_04(rdy_in_04),
        .data_in_05(data_in_05),
        .valid_in_05(valid_in_05),
        .rdy_in_05(rdy_in_05),
        .data_in_06(data_in_06),
        .valid_in_06(valid_in_06),
        .rdy_in_06(rdy_in_06),
        .data_in_07(data_in_07),
        .valid_in_07(valid_in_07),
        .rdy_in_07(rdy_in_07),
        .data_in_08(data_in_08),
        .valid_in_08(valid_in_08),
        .rdy_in_08(rdy_in_08),
        .data_in_09(data_in_09),
        .valid_in_09(valid_in_09),
        .rdy_in_09(rdy_in_09),
        .data_in_10(data_in_10),
        .valid_in_10(valid_in_10),
        .rdy_in_10(rdy_in_10),
        .data_in_11(data_in_11),
        .valid_in_11(valid_in_11),
        .rdy_in_11(rdy_in_11),
        .data_in_12(data_in_12),
        .valid_in_12(valid_in_12),
        .rdy_in_12(rdy_in_12),
        .data_in_13(data_in_13),
        .valid_in_13(valid_in_13),
        .rdy_in_13(rdy_in_13),
        .data_in_14(data_in_14),
        .valid_in_14(valid_in_14),
        .rdy_in_14(rdy_in_14),
        .data_in_15(data_in_15),
        .valid_in_15(valid_in_15),
        .rdy_in_15(rdy_in_15)
    );

    initial begin
        valid_in_00 = 0;
        valid_in_01 = 0;
        valid_in_02 = 0;
        valid_in_03 = 0;
        rdy_out = 0;
        data_in_00 = 0;
        data_in_01 = 0;
        data_in_02 = 0;
        data_in_03 = 0;
        
        // simutaneous data strobe 
        #10;
        valid_in_00 = 1;
        valid_in_01 = 1;
        valid_in_02 = 1;
        valid_in_03 = 1;
        data_in_00 = 8'h11;
        data_in_01 = 8'h22;
        data_in_02 = 8'h33;
        data_in_03 = 8'h44;
        rdy_out = 1;

        #10;
        valid_in_00 = 0;
        valid_in_01 = 0;
        valid_in_02 = 0;
        valid_in_03 = 0;
    
        // interleaved data strobe
        #10;
        valid_in_00 = 1;
        data_in_00 = 8'h12;
        #10;
        valid_in_01 = 1;
        data_in_01 = 8'h34;
        valid_in_03 = 1;
        data_in_03 = 8'h78;
        #10;
        valid_in_02 = 1;
        data_in_02 = 8'h56;

        #10;
        valid_in_00 = 0;
        valid_in_01 = 0;
        valid_in_02 = 0;
        valid_in_03 = 0;

        // blocked
        #10;
        rdy_out = 0;
        valid_in_00 = 1;
        data_in_00 = 8'h55;
        valid_in_02 = 1;
        data_in_02 = 8'h77;
        #10;
        valid_in_01 = 1;
        data_in_01 = 8'h66;
        valid_in_03 = 1;
        data_in_03 = 8'h88;
        #10;
        rdy_out = 1;
        #10;
        valid_in_00 = 0;
        valid_in_01 = 0;
        valid_in_02 = 0;
        valid_in_03 = 0;

    end


endmodule
