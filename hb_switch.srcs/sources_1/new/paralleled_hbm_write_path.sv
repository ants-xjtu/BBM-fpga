`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 05/08/2025 02:55:08 PM
// Design Name: 
// Module Name: paralleled_hbm_write_path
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


module paralleled_hbm_write_path #(
    parameter N = 4,
    parameter INPUT_DATA_WIDTH = 1024,
    parameter OUTPUT_DATA_WIDTH = 256,
    parameter DEPTH_WIDTH = 10 // 1K
)(
    // clock and reset
    input clk,
    input rst_n,
    // data in
    input [INPUT_DATA_WIDTH-1:0] wdata_in,
    input valid_in,
    output rdy_in,
    // cnt
    output [DEPTH_WIDTH:0] cnt,
    // data out
    // port 0
    output [OUTPUT_DATA_WIDTH-1:0] wdata_out_00,
    output valid_out_00,
    input rdy_out_00,
    // port 1
    output [OUTPUT_DATA_WIDTH-1:0] wdata_out_01,
    output valid_out_01,
    input rdy_out_01,
    // port 2
    output [OUTPUT_DATA_WIDTH-1:0] wdata_out_02,
    output valid_out_02,
    input rdy_out_02,
    // port 3
    output [OUTPUT_DATA_WIDTH-1:0] wdata_out_03,
    output valid_out_03,
    input rdy_out_03,
    // port 4
    output [OUTPUT_DATA_WIDTH-1:0] wdata_out_04,
    output valid_out_04,
    input rdy_out_04,
    // port 5
    output [OUTPUT_DATA_WIDTH-1:0] wdata_out_05,
    output valid_out_05,
    input rdy_out_05,
    // port 6
    output [OUTPUT_DATA_WIDTH-1:0] wdata_out_06,
    output valid_out_06,
    input rdy_out_06,
    // port 7
    output [OUTPUT_DATA_WIDTH-1:0] wdata_out_07,
    output valid_out_07,
    input rdy_out_07,
    // port 8
    output [OUTPUT_DATA_WIDTH-1:0] wdata_out_08,
    output valid_out_08,
    input rdy_out_08,
    // port 9
    output [OUTPUT_DATA_WIDTH-1:0] wdata_out_09,
    output valid_out_09,
    input rdy_out_09,
    // port 10
    output [OUTPUT_DATA_WIDTH-1:0] wdata_out_10,
    output valid_out_10,
    input rdy_out_10,
    // port 11
    output [OUTPUT_DATA_WIDTH-1:0] wdata_out_11,
    output valid_out_11,
    input rdy_out_11,
    // port 12
    output [OUTPUT_DATA_WIDTH-1:0] wdata_out_12,
    output valid_out_12,
    input rdy_out_12,
    // port 13
    output [OUTPUT_DATA_WIDTH-1:0] wdata_out_13,
    output valid_out_13,
    input rdy_out_13,
    // port 14
    output [OUTPUT_DATA_WIDTH-1:0] wdata_out_14,
    output valid_out_14,
    input rdy_out_14,
    // port 15
    output [OUTPUT_DATA_WIDTH-1:0] wdata_out_15,
    output valid_out_15,
    input rdy_out_15
    );

    wire rd_en;
    wire empty;
    wire full;
    wire [INPUT_DATA_WIDTH-1:0] dout;
    wire [DEPTH_WIDTH:0] dcnt;

    assign rdy_in = ~full;

    write_queue_t wqueue (
        .clk(clk),
        .srst(~rst_n),
        .rd_en(rd_en && ~empty),
        .empty(empty),
        .dout(dout),
        .wr_en(valid_in && ~full),
        .full(full),
        .din(wdata_in),
        .data_count(cnt)
    );

    splitter #(
        .N(N),
        .INPUT_DATA_WIDTH(INPUT_DATA_WIDTH)
    ) spl (
        .data_in(dout),
        .valid_in(~empty),
        .rdy_in(rd_en),
        .data_out_00(wdata_out_00),
        .valid_out_00(valid_out_00),
        .rdy_out_00(rdy_out_00),
        .data_out_01(wdata_out_01),
        .valid_out_01(valid_out_01),
        .rdy_out_01(rdy_out_01),
        .data_out_02(wdata_out_02),
        .valid_out_02(valid_out_02),
        .rdy_out_02(rdy_out_02),
        .data_out_03(wdata_out_03),
        .valid_out_03(valid_out_03),
        .rdy_out_03(rdy_out_03),
        .data_out_04(wdata_out_04),
        .valid_out_04(valid_out_04),
        .rdy_out_04(rdy_out_04),
        .data_out_05(wdata_out_05),
        .valid_out_05(valid_out_05),
        .rdy_out_05(rdy_out_05),
        .data_out_06(wdata_out_06),
        .valid_out_06(valid_out_06),
        .rdy_out_06(rdy_out_06),
        .data_out_07(wdata_out_07),
        .valid_out_07(valid_out_07),
        .rdy_out_07(rdy_out_07),
        .data_out_08(wdata_out_08),
        .valid_out_08(valid_out_08),
        .rdy_out_08(rdy_out_08),
        .data_out_09(wdata_out_09),
        .valid_out_09(valid_out_09),
        .rdy_out_09(rdy_out_09),
        .data_out_10(wdata_out_10),
        .valid_out_10(valid_out_10),
        .rdy_out_10(rdy_out_10),
        .data_out_11(wdata_out_11),
        .valid_out_11(valid_out_11),
        .rdy_out_11(rdy_out_11),
        .data_out_12(wdata_out_12),
        .valid_out_12(valid_out_12),
        .rdy_out_12(rdy_out_12),
        .data_out_13(wdata_out_13),
        .valid_out_13(valid_out_13),
        .rdy_out_13(rdy_out_13),
        .data_out_14(wdata_out_14),
        .valid_out_14(valid_out_14),
        .rdy_out_14(rdy_out_14),
        .data_out_15(wdata_out_15),
        .valid_out_15(valid_out_15),
        .rdy_out_15(rdy_out_15)
    );

endmodule
