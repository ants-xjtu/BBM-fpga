`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 05/09/2025 07:18:16 PM
// Design Name: 
// Module Name: splitter_tb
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


module splitter_tb(

    );

    parameter INPUT_DATA_WIDTH = 32;
    parameter N = 4;
    parameter OUTPUT_DATA_WIDTH = INPUT_DATA_WIDTH / N;

    // input
    reg  [INPUT_DATA_WIDTH-1:0] data_in;
    reg valid_in;
    wire rdy_in;
    // output
    wire [OUTPUT_DATA_WIDTH-1:0] data_out_00;
    wire valid_out_00;
    reg rdy_out_00;
    wire [OUTPUT_DATA_WIDTH-1:0] data_out_01;
    wire valid_out_01;
    reg rdy_out_01;
    wire [OUTPUT_DATA_WIDTH-1:0] data_out_02;
    wire valid_out_02;
    reg rdy_out_02;
    wire [OUTPUT_DATA_WIDTH-1:0] data_out_03;
    wire valid_out_03;
    reg rdy_out_03;
    wire [OUTPUT_DATA_WIDTH-1:0] data_out_04;
    wire valid_out_04;
    reg rdy_out_04;
    wire [OUTPUT_DATA_WIDTH-1:0] data_out_05;
    wire valid_out_05;
    reg rdy_out_05;
    wire [OUTPUT_DATA_WIDTH-1:0] data_out_06;
    wire valid_out_06;
    reg rdy_out_06;
    wire [OUTPUT_DATA_WIDTH-1:0] data_out_07;
    wire valid_out_07;
    reg rdy_out_07;
    wire [OUTPUT_DATA_WIDTH-1:0] data_out_08;
    wire valid_out_08;
    reg rdy_out_08;
    wire [OUTPUT_DATA_WIDTH-1:0] data_out_09;
    wire valid_out_09;
    reg rdy_out_09;
    wire [OUTPUT_DATA_WIDTH-1:0] data_out_10;
    wire valid_out_10;
    reg rdy_out_10;
    wire [OUTPUT_DATA_WIDTH-1:0] data_out_11;
    wire valid_out_11;
    reg rdy_out_11;
    wire [OUTPUT_DATA_WIDTH-1:0] data_out_12;
    wire valid_out_12;
    reg rdy_out_12;
    wire [OUTPUT_DATA_WIDTH-1:0] data_out_13;
    wire valid_out_13;
    reg rdy_out_13;
    wire [OUTPUT_DATA_WIDTH-1:0] data_out_14;
    wire valid_out_14;
    reg rdy_out_14;
    wire [OUTPUT_DATA_WIDTH-1:0] data_out_15;
    wire valid_out_15;
    reg rdy_out_15;

    splitter #(
        .N(N),
        .INPUT_DATA_WIDTH(INPUT_DATA_WIDTH)
    ) dut (
        .data_in(data_in),
        .valid_in(valid_in),
        .rdy_in(rdy_in),
        .data_out_00(data_out_00),
        .valid_out_00(valid_out_00),
        .rdy_out_00(rdy_out_00),
        .data_out_01(data_out_01),
        .valid_out_01(valid_out_01),
        .rdy_out_01(rdy_out_01),
        .data_out_02(data_out_02),
        .valid_out_02(valid_out_02),
        .rdy_out_02(rdy_out_02),
        .data_out_03(data_out_03),
        .valid_out_03(valid_out_03),
        .rdy_out_03(rdy_out_03),
        .data_out_04(data_out_04),
        .valid_out_04(valid_out_04),
        .rdy_out_04(rdy_out_04),
        .data_out_05(data_out_05),
        .valid_out_05(valid_out_05),
        .rdy_out_05(rdy_out_05),
        .data_out_06(data_out_06),
        .valid_out_06(valid_out_06),
        .rdy_out_06(rdy_out_06),
        .data_out_07(data_out_07),
        .valid_out_07(valid_out_07),
        .rdy_out_07(rdy_out_07),
        .data_out_08(data_out_08),
        .valid_out_08(valid_out_08),
        .rdy_out_08(rdy_out_08),
        .data_out_09(data_out_09),
        .valid_out_09(valid_out_09),
        .rdy_out_09(rdy_out_09),
        .data_out_10(data_out_10),
        .valid_out_10(valid_out_10),
        .rdy_out_10(rdy_out_10),
        .data_out_11(data_out_11),
        .valid_out_11(valid_out_11),
        .rdy_out_11(rdy_out_11),
        .data_out_12(data_out_12),
        .valid_out_12(valid_out_12),
        .rdy_out_12(rdy_out_12),
        .data_out_13(data_out_13),
        .valid_out_13(valid_out_13),
        .rdy_out_13(rdy_out_13),
        .data_out_14(data_out_14),
        .valid_out_14(valid_out_14),
        .rdy_out_14(rdy_out_14),
        .data_out_15(data_out_15),
        .valid_out_15(valid_out_15),
        .rdy_out_15(rdy_out_15)
    );

    initial begin
        #10;
        data_in = 32'h12345678;
        valid_in = 1;
        rdy_out_00 = 1;
        rdy_out_01 = 1;
        rdy_out_02 = 1;
        rdy_out_03 = 1;

        #10;
        valid_in = 0;
        rdy_out_00 = 0;
        rdy_out_01 = 0;
        rdy_out_02 = 0;
        rdy_out_03 = 0;

        #10;
        valid_in = 1;
        data_in = 32'h11223344;
        rdy_out_00 = 1;
        rdy_out_03 = 1;
        #10;
        rdy_out_01 = 1;
        #10;
        rdy_out_02 = 1;

        #10;
        valid_in = 0;
        data_in = 32'hx;
    end
    
endmodule
