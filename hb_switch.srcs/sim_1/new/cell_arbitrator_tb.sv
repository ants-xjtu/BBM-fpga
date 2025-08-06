`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 08/03/2025 08:17:05 PM
// Design Name: 
// Module Name: cell_arbitrator_tb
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


module cell_arbitrator_tb(

    );

    parameter DATA_WIDTH = 8;
    parameter CELL_ID_WIDTH = 64;
    parameter CELL_PREFETCH_ADDR_WIDTH = 8;
    localparam READ_META_WIDTH = CELL_ID_WIDTH + CELL_PREFETCH_ADDR_WIDTH;

    reg clk;
    reg rst_n;

    reg [DATA_WIDTH-1:0] rdata_in_0;
    wire [READ_META_WIDTH-1:0] read_meta_in_0;
    reg rdata_valid_in_0;
    wire rdata_rd_in_0;

    reg [DATA_WIDTH-1:0] rdata_in_1;
    wire [READ_META_WIDTH-1:0] read_meta_in_1;
    reg rdata_valid_in_1;
    wire rdata_rd_in_1;

    wire [DATA_WIDTH-1:0] rdata_out;
    wire [READ_META_WIDTH-1:0] read_meta_out;
    wire rdata_valid_out;
    reg rdata_rd_out;

    reg [CELL_ID_WIDTH-1:0] id_in_0;
    reg [CELL_ID_WIDTH-1:0] id_in_1;
    reg [CELL_PREFETCH_ADDR_WIDTH-1:0] prefetch_in_0;
    reg [CELL_PREFETCH_ADDR_WIDTH-1:0] prefetch_in_1;

    assign read_meta_in_0 = {prefetch_in_0, id_in_0};
    assign read_meta_in_1 = {prefetch_in_1, id_in_1};

    wire [CELL_ID_WIDTH-1:0] id_out;
    wire [CELL_PREFETCH_ADDR_WIDTH-1:0] prefetch_out;

    assign id_out = read_meta_out[CELL_ID_WIDTH-1:0];
    assign prefetch_out = read_meta_out[READ_META_WIDTH-1:CELL_ID_WIDTH];

    cell_arbitrator #(
        .DATA_WIDTH(DATA_WIDTH),
        .CELL_ID_WIDTH(CELL_ID_WIDTH),
        .CELL_PREFETCH_ADDR_WIDTH(CELL_PREFETCH_ADDR_WIDTH)
    ) cell_arbitrator_i (
        .clk(clk),
        .rst_n(rst_n),
        .rdata_in_0(rdata_in_0),
        .read_meta_in_0(read_meta_in_0),
        .rdata_valid_in_0(rdata_valid_in_0),
        .rdata_rd_in_0(rdata_rd_in_0),
        .rdata_in_1(rdata_in_1),
        .read_meta_in_1(read_meta_in_1),
        .rdata_valid_in_1(rdata_valid_in_1),
        .rdata_rd_in_1(rdata_rd_in_1),
        .rdata_out(rdata_out),
        .read_meta_out(read_meta_out),
        .rdata_valid_out(rdata_valid_out),
        .rdata_rd_out(rdata_rd_out)
    );

    always begin
        clk = 1;
        #5;
        clk = 0;
        #5;
    end

    initial begin
        rst_n = 0;
        rdata_valid_in_0 = 0;
        rdata_valid_in_1 = 0;
        rdata_rd_out = 0;

        #11
        rst_n = 1;
        rdata_rd_out = 1;

        #10
        rdata_valid_in_0 = 1;
        rdata_in_0 = 8'h55;
        id_in_0 = 10;
        prefetch_in_0 = 1;

        #10
        rdata_valid_in_0 = 0;

        #10
        rdata_valid_in_1 = 1;
        rdata_in_1 = 8'haa;
        id_in_1 = 20;
        prefetch_in_1 = 2;
        
        #10
        rdata_valid_in_1 = 0;

        #10
        rdata_valid_in_0 = 1;
        rdata_in_0 = 8'h55;
        id_in_0 = 30;
        prefetch_in_0 = 3;

        #10
        rdata_valid_in_0 = 0;
        rdata_valid_in_1 = 1;
        rdata_in_1 = 8'haa;
        id_in_1 = 40;
        prefetch_in_1 = 4;

        #10
        rdata_valid_in_0 = 1;
        rdata_in_0 = 8'h55;
        id_in_0 = 50;
        prefetch_in_0 = 5;

        rdata_valid_in_1 = 1;
        rdata_in_1 = 8'haa;
        id_in_1 = 60;
        prefetch_in_1 = 6;

        #10
        rdata_valid_in_0 = 1;
        rdata_in_0 = 8'h55;
        id_in_0 = 60;
        prefetch_in_0 = 7;

        rdata_valid_in_1 = 1;
        rdata_in_1 = 8'haa;
        id_in_1 = 70;
        prefetch_in_1 = 8;

        #10
        rdata_valid_in_0 = 0;
        rdata_valid_in_1 = 0;

        #10
        rdata_valid_in_0 = 1;
        rdata_in_0 = 8'h55;
        id_in_0 = 70;
        prefetch_in_0 = 9;
        
        #10
        rdata_rd_out = 0;
        rdata_valid_in_0 = 1;
        rdata_in_0 = 8'h55;
        id_in_0 = 80;
        prefetch_in_0 = 10;

        #10
        rdata_rd_out = 1;

        #10
        rdata_valid_in_0 = 0;

        #10
        rdata_valid_in_1 = 1;
        rdata_in_1 = 8'haa;
        id_in_1 = 90;
        prefetch_in_1 = 11;

        #10
        rdata_rd_out = 0;
        rdata_valid_in_1 = 1;
        rdata_in_1 = 8'haa;
        id_in_1 = 100;
        prefetch_in_1 = 12;

        #10
        rdata_rd_out = 1;

        #10
        rdata_valid_in_1 = 0;

    end

endmodule
