`timescale 1ns / 1ps

module dram_cell_arbitrator_tb(

    );

    parameter DATA_WIDTH = 8;
    parameter CELL_ID_WIDTH = 64;
    parameter PREFETCH_ADDR_WIDTH = 10;
    parameter DRAM_BUCKET_ADDR_WIDTH = 16;
    localparam DRAM_READ_META_WIDTH = DRAM_BUCKET_ADDR_WIDTH + CELL_ID_WIDTH + PREFETCH_ADDR_WIDTH;

    // clock and reset
    reg clk;
    reg rst_n;
    // port 1
    reg [DATA_WIDTH-1:0] rdata_in_0;
    wire [DRAM_READ_META_WIDTH-1:0] read_meta_in_0;
    reg rdata_valid_in_0;
    wire rdata_rd_in_0;
    // port 2
    reg [DATA_WIDTH-1:0] rdata_in_1;
    wire [DRAM_READ_META_WIDTH-1:0] read_meta_in_1;
    reg rdata_valid_in_1;
    wire rdata_rd_in_1;
    // output
    wire [DATA_WIDTH-1:0] rdata_out;
    wire [DRAM_READ_META_WIDTH-1:0] read_meta_out;
    wire rdata_valid_out;
    reg rdata_rd_out;
    // start signal
    wire running;

    reg [CELL_ID_WIDTH-1:0] id_in_0;
    reg [CELL_ID_WIDTH-1:0] id_in_1;
    reg [PREFETCH_ADDR_WIDTH-1:0] prefetch_in_0;
    reg [PREFETCH_ADDR_WIDTH-1:0] prefetch_in_1;
    reg [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_bucket_in_0;
    reg [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_bucket_in_1;

    assign read_meta_in_0 = {dram_bucket_in_0, prefetch_in_0, id_in_0};
    assign read_meta_in_1 = {dram_bucket_in_1, prefetch_in_1, id_in_1};

    wire [CELL_ID_WIDTH-1:0] id_out;
    wire [PREFETCH_ADDR_WIDTH-1:0] prefetch_out;
    wire [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_bucket_out;

    assign {dram_bucket_out, prefetch_out, id_out} = read_meta_out;

    dram_cell_arbitrator #(
        .DATA_WIDTH(DATA_WIDTH),
        .CELL_ID_WIDTH(CELL_ID_WIDTH),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH)
    ) UUT (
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
        .rdata_rd_out(rdata_rd_out),
        .running(running)
    );

    always begin
        clk = 1;
        #5;
        clk = 0;
        #5;
    end

    initial begin
        $dumpfile("dram_cell_arbitrator_tb.vcd");
        $dumpvars(0, dram_cell_arbitrator_tb);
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
        dram_bucket_in_0 = 100;

        #10
        rdata_valid_in_0 = 0;

        #10
        rdata_valid_in_1 = 1;
        rdata_in_1 = 8'haa;
        id_in_1 = 20;
        prefetch_in_1 = 2;
        dram_bucket_in_1 = 200;
        
        #10
        rdata_valid_in_1 = 0;

        #10
        rdata_valid_in_0 = 1;
        rdata_in_0 = 8'h55;
        id_in_0 = 30;
        prefetch_in_0 = 3;
        dram_bucket_in_0 = 300;

        #10
        rdata_valid_in_0 = 0;
        rdata_valid_in_1 = 1;
        rdata_in_1 = 8'haa;
        id_in_1 = 40;
        prefetch_in_1 = 4;
        dram_bucket_in_1 = 400;

        #10
        rdata_valid_in_0 = 1;
        rdata_in_0 = 8'h55;
        id_in_0 = 50;
        prefetch_in_0 = 5;
        dram_bucket_in_0 = 500;

        rdata_valid_in_1 = 1;
        rdata_in_1 = 8'haa;
        id_in_1 = 60;
        prefetch_in_1 = 6;
        dram_bucket_in_1 = 600;

        #10
        rdata_valid_in_0 = 1;
        rdata_in_0 = 8'h55;
        id_in_0 = 70;
        prefetch_in_0 = 7;
        dram_bucket_in_0 = 700;

        rdata_valid_in_1 = 1;
        rdata_in_1 = 8'haa;
        id_in_1 = 80;
        prefetch_in_1 = 8;
        dram_bucket_in_1 = 800;

        #10
        rdata_valid_in_0 = 0;
        
        #10
        rdata_valid_in_1 = 0;
        rdata_valid_in_0 = 1;
        rdata_in_0 = 8'h55;
        id_in_0 = 90;
        prefetch_in_0 = 9;
        dram_bucket_in_0 = 900;

        #10
        rdata_rd_out = 0;
        rdata_valid_in_0 = 1;
        rdata_in_0 = 8'h55;
        id_in_0 = 100;
        prefetch_in_0 = 10;
        dram_bucket_in_0 = 1000;

        #10
        rdata_rd_out = 1;

        #10

        #10
        rdata_valid_in_0 = 0;
        rdata_valid_in_1 = 1;
        rdata_in_1 = 8'haa;
        id_in_1 = 110;
        prefetch_in_1 = 11;
        dram_bucket_in_1 = 1100;

        #10
        rdata_rd_out = 0;
        rdata_valid_in_1 = 1;
        rdata_in_1 = 8'haa;
        id_in_1 = 120;
        prefetch_in_1 = 12;
        dram_bucket_in_1 = 1200;

        #10
        rdata_rd_out = 1;

        #10
        rdata_valid_in_1 = 0;

        #1000;
        $finish;
    end

endmodule