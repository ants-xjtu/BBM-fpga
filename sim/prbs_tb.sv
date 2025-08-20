`timescale 1ns / 1ps

module prbs_tb (

);
    
    localparam PRBS_WIDTH = 23;
    localparam POLY_TAP0 = 18;
    localparam POLY_TAP1 = 23;

    reg clk;
    reg rst_n;

    reg [PRBS_WIDTH-1:0] prbs_seed;
    reg prbs_load_seed;
    reg prbs_en;
    
    wire [PRBS_WIDTH-1:0] prbs_out;

    prbs #(
        .PRBS_WIDTH(PRBS_WIDTH),
        .POLY_TAP0(POLY_TAP0),
        .POLY_TAP1(POLY_TAP1)
    ) UUT (
        .clk(clk),
        .rst_n(rst_n),
        .prbs_seed(prbs_seed),
        .prbs_load_seed(prbs_load_seed),
        .prbs_en(prbs_en),
        .prbs_out(prbs_out)
    );

    always begin
        clk = 1;
        #5;
        clk = 0;
        #5;
    end

    initial begin
        rst_n = 0;
        prbs_load_seed = 0;
        prbs_en = 0;

        #11
        rst_n = 1;

        #10
        prbs_load_seed = 1;
        prbs_seed = 23'h123456;
        
        #10
        prbs_load_seed = 0;

        #10
        prbs_en = 1;

    end

endmodule