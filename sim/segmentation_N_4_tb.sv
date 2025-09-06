`timescale 1ns / 1ps

module segmentation_N_4_tb(

    );

    parameter N = 4;
    parameter INPUT_DATA_WIDTH = 32;
    parameter OUTPUT_DATA_WIDTH = 8;
    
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
    wire [1:0] d_cnt;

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
        $dumpfile("segmentation_N_4_tb.vcd");
        $dumpvars(0, segmentation_N_4_tb);
    end

    initial begin
        rst_n = 0;
        #11;
        rst_n = 1;

        #10;
        rdy_out = 1;

        // one data strobe
        #10;
        data_in = 32'h12345678;
        valid_in = 1;
        #10;
        valid_in = 0;

        #40;

        // one data strobe
        #10;
        data_in = 32'h11223344;
        valid_in = 1;
        #10;
        valid_in = 0;

        #40;

        // two consecutive data strobe
        #10;
        data_in = 32'h12478687;
        valid_in = 1;
        #10;
        data_in = 32'haa33dd55;
        #40;
        valid_in = 0;   

        #40;

        // data strob more than one cycle
        #10;
        data_in = 32'h55667788;
        valid_in = 1;
        #10;
        valid_in = 0;
        #20;
        rdy_out = 0;
        #10;
        rdy_out = 1;
        #10;
        rdy_out = 0;
        #20;
        rdy_out = 1;
        #10;
        rdy_out = 0;
        #10;
        rdy_out = 1;

        #1000;
        $finish;
    end

endmodule
