`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07/30/2025 01:24:49 PM
// Design Name: 
// Module Name: segmentation_N_1_tb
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


module segmentation_N_1_tb(

    );

    parameter N = 1;
    parameter INPUT_DATA_WIDTH = 32;
    parameter OUTPUT_DATA_WIDTH = 32;
    
    // clock and reset
    reg clk;
    reg rst_n;
    // data input
    reg [INPUT_DATA_WIDTH-1:0] data_in;
    reg valid_in;
    wire rdy_in;
    // data output
    wire [OUTPUT_DATA_WIDTH-1:0] data_out;
    wire valid_out;
    wire last_out;
    reg rdy_out;
    // start signal
    wire running;
    // debug
    wire d_cnt;

    segmentation #(
        .N(N),
        .INPUT_DATA_WIDTH(INPUT_DATA_WIDTH)
    ) UUT (
        .clk(clk),
        .rst_n(rst_n),
        .data_in(data_in),
        .valid_in(valid_in),
        .rdy_in(rdy_in),
        .data_out(data_out),
        .valid_out(valid_out),
        .last_out(last_out),
        .rdy_out(rdy_out),
        .running(running),
        .d_cnt(d_cnt)
    );

    always begin
        clk = 1'b1;
        #5;
        clk = 1'b0;
        #5;
    end

    initial begin
        rst_n = 0;
        #11;
        rst_n = 1;

        #10;
        rdy_out = 1;
        
        // one data strobe
        #10;
        data_in = 32'h11223344;
        valid_in = 1;
        #10;
        valid_in = 0;

        // one data strobe
        #10;
        data_in = 32'h12345678;
        valid_in = 1;
        #10;
        valid_in = 0;

        // two consecutive data strobe
        #10;
        valid_in = 1;
        data_in = 32'h50505050;
        #10;
        data_in = 32'h22334455;
        #10;
        valid_in = 0;

        #40;

        // data strob more than one cycle
        data_in = 32'h12564156;
        valid_in = 1;
        #10;
        data_in = 32'h55667788;
        #10;
        data_in = 32'h15342664;
        rdy_out = 0;
        #10;
        rdy_out = 1;
        #10;
        data_in = 32'haa33dd55;
        rdy_out = 0;
        #20;
        rdy_out = 1;
        #10;
        valid_in = 0;
        rdy_out = 0;
        #10;
        rdy_out = 1;

        #1000;
        $finish;
    end

endmodule
