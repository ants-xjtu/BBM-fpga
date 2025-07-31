`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07/30/2025 01:33:26 PM
// Design Name: 
// Module Name: integration_N_4_tb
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


module integration_N_4_tb(

    );

    parameter N = 4;
    parameter INPUT_DATA_WIDTH = 8;
    parameter OUTPUT_DATA_WIDTH = 32;

    reg clk;
    reg rst_n;
    reg [INPUT_DATA_WIDTH-1:0] data_in;
    reg valid_in;
    wire rdy_in;
    wire [OUTPUT_DATA_WIDTH-1:0] data_out;
    wire valid_out;
    reg last_in;
    reg rdy_out;
    wire [1:0] cnt;

    integration #(
        .N(N),
        .INPUT_DATA_WIDTH(INPUT_DATA_WIDTH)
    ) integration_i (
        .d_cnt(cnt),
        .clk(clk),
        .rst_n(rst_n),
        .data_in(data_in),
        .valid_in(valid_in),
        .last_in(last_in),
        .rdy_in(rdy_in),
        .data_out(data_out),
        .valid_out(valid_out),
        .rdy_out(rdy_out)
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
        last_in = 0;

        // one data strobe
        #10;
        valid_in = 1;
        data_in = 8'h11;
        #10;
        data_in = 8'h22;
        #10;
        data_in = 8'h33;
        #10;
        data_in = 8'h44;
        last_in = 1;
        #10;
        valid_in = 0;
        last_in = 0;

        // one data strobe
        #20;
        valid_in = 1;
        data_in = 8'h55;
        #10;
        data_in = 8'h66;
        #10;
        data_in = 8'h77;
        #10;
        data_in = 8'h88;
        last_in = 1;
        #10;
        valid_in = 0;
        last_in = 0;
        
        #40;

        // two consecutive data strobe
        #10;
        valid_in = 1;
        data_in = 8'h12;
        #10;
        data_in = 8'h34;
        #10;
        data_in = 8'h56;
        #10;
        data_in = 8'h78;
        last_in = 1;
        #10;
        data_in = 8'h22;
        last_in = 0;
        #10;
        data_in = 8'h33;
        #10;
        data_in = 8'h44;
        #10;
        data_in = 8'h55;
        last_in = 1;
        #10;
        last_in = 0;
        valid_in = 0;

        #10;
        rdy_out = 0;

        #40;

        // test rdy
        #10;
        valid_in = 1;
        data_in = 8'h66;
        #10;
        data_in = 8'h77;
        rdy_out = 1;
        #10;
        data_in = 8'h88;
        #10;
        data_in = 8'h99;
        last_in = 1;
        #10;
        last_in = 0;
        data_in = 8'ha0;
        #10;
        data_in = 8'ha1;
        rdy_out = 0;
        #10;
        data_in = 8'ha2;
        #10;
        data_in = 8'ha3;
        last_in = 1;
        #10;
        valid_in = 0;
        last_in = 0;
        #20;
        rdy_out = 1;

    end


endmodule
