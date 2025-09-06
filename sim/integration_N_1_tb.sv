`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07/30/2025 01:41:50 PM
// Design Name: 
// Module Name: integration_N_1_tb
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


module integration_N_1_tb(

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
    reg last_in;
    reg rdy_out;
    // start signal
    wire running;
    // debug
    wire d_cnt;

    integration #(
        .N(N),
        .INPUT_DATA_WIDTH(INPUT_DATA_WIDTH)
    ) integration_i (
        .d_cnt(d_cnt),
        .clk(clk),
        .rst_n(rst_n),
        .data_in(data_in),
        .valid_in(valid_in),
        .last_in(last_in),
        .rdy_in(rdy_in),
        .data_out(data_out),
        .valid_out(valid_out),
        .rdy_out(rdy_out),
        .running(running)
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
        valid_in = 1;
        data_in = 32'h11223344;
        last_in = 1;
        #10;
        valid_in = 0;
        last_in = 0;
        
        #10;
        valid_in = 1;
        data_in = 32'h12345678;
        last_in = 1;
        #10;
        valid_in = 0;
        last_in = 0;

        #40;

        // two consecutive data strobe
        #10;
        valid_in = 1;
        data_in = 32'h12478687;
        last_in = 1;
        #10;
        data_in = 32'h22334455;
        #10;
        last_in = 0;
        valid_in = 0;

        #40;

        // more than one cycle
        #10;
        valid_in = 1;
        data_in = 32'h12564156;
        last_in = 1;
        #10;
        data_in = 32'h15342664;
        #10;
        data_in = 32'h55667788;
        rdy_out = 0;
        #10;
        rdy_out = 1;
        #10;
        rdy_out = 0;
        data_in = 32'h12341234;
        #20;
        rdy_out = 1;
        #10;
        valid_in = 0;
        last_in = 0;
        rdy_out = 0;
        #10;
        rdy_out = 1;
        
        #1000;
        $finish;
    end

endmodule
