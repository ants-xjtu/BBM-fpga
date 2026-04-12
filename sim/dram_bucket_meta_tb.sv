`timescale 1ns / 1ps

module dram_bucket_meta_tb (

);

    parameter PREFETCH_ADDR_WIDTH = 9;
    parameter BATCH_SIZE = 8;
    parameter DRAM_BUCKET_ADDR_WIDTH = 14;
    localparam DRAM_META_WIDTH = PREFETCH_ADDR_WIDTH * BATCH_SIZE;
    localparam CLOCK_PERIOD = 10;

    // clock and reset
    reg clk;
    reg rst_n;

    // meta in
    reg [DRAM_META_WIDTH-1:0] dram_meta_in;
    reg [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_bucket_addr_wr;
    reg dram_meta_wr_en;

    // meta out
    wire [DRAM_META_WIDTH-1:0] dram_meta_out;
    reg dram_meta_rd_en;
    reg [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_bucket_addr_rd;

    wire running;

    dram_bucket_meta #(
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .BATCH_SIZE(BATCH_SIZE),
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH)
    ) UUT (
        .clk(clk),
        .rst_n(rst_n),
        .dram_meta_in(dram_meta_in),
        .dram_bucket_addr_wr(dram_bucket_addr_wr),
        .dram_meta_wr_en(dram_meta_wr_en),
        .dram_meta_out(dram_meta_out),
        .dram_meta_rd_en(dram_meta_rd_en),
        .dram_bucket_addr_rd(dram_bucket_addr_rd),
        .running(running)
    );

    always begin
        clk = 1;
        #(CLOCK_PERIOD / 2);
        clk = 0;
        #(CLOCK_PERIOD / 2);
    end

    initial begin
        $dumpfile("dram_bucket_meta_tb.vcd");
        $dumpvars(0, dram_bucket_meta_tb);
    end

    initial begin
        rst_n = 0;
        dram_meta_in = 0;
        dram_bucket_addr_wr = 0;
        dram_meta_wr_en = 0;
        dram_meta_rd_en = 0;
        dram_bucket_addr_rd = 0;

        #(CLOCK_PERIOD * 2);
        #1;
        rst_n = 1;

        #(CLOCK_PERIOD * 2);

        // write first group
        dram_meta_wr_en = 1;
        dram_bucket_addr_wr = 0;
        dram_meta_in = {
            9'h008, 9'h007, 9'h006, 9'h005,
            9'h004, 9'h003, 9'h002, 9'h001
        };
        #(CLOCK_PERIOD);
        dram_bucket_addr_wr = 1;
        dram_meta_in = {
            9'h018, 9'h017, 9'h016, 9'h015,
            9'h014, 9'h013, 9'h012, 9'h011
        };
        #(CLOCK_PERIOD);
        dram_meta_wr_en = 0;

        // read first group
        dram_meta_rd_en = 1;
        dram_bucket_addr_rd = 1;
        #(CLOCK_PERIOD);
        dram_bucket_addr_rd = 0;
        #(CLOCK_PERIOD);
        dram_meta_rd_en = 0;

        #(CLOCK_PERIOD);

        // overwrite existing entries
        dram_meta_wr_en = 1;
        dram_bucket_addr_wr = 0;
        dram_meta_in = {
            9'h028, 9'h027, 9'h026, 9'h025,
            9'h024, 9'h023, 9'h022, 9'h021
        };
        #(CLOCK_PERIOD);
        dram_bucket_addr_wr = 1;
        dram_meta_in = {
            9'h038, 9'h037, 9'h036, 9'h035,
            9'h034, 9'h033, 9'h032, 9'h031
        };
        #(CLOCK_PERIOD);
        dram_meta_wr_en = 0;

        // read overwritten entries
        dram_meta_rd_en = 1;
        dram_bucket_addr_rd = 1;
        #(CLOCK_PERIOD);
        dram_bucket_addr_rd = 0;
        #(CLOCK_PERIOD);
        dram_meta_rd_en = 0;

        #(CLOCK_PERIOD);

        // continuous write burst
        dram_meta_wr_en = 1;
        dram_bucket_addr_wr = 16;
        dram_meta_in = {
            9'h048, 9'h047, 9'h046, 9'h045,
            9'h044, 9'h043, 9'h042, 9'h041
        };
        #(CLOCK_PERIOD);
        dram_bucket_addr_wr = 17;
        dram_meta_in = {
            9'h058, 9'h057, 9'h056, 9'h055,
            9'h054, 9'h053, 9'h052, 9'h051
        };
        #(CLOCK_PERIOD);
        dram_bucket_addr_wr = 18;
        dram_meta_in = {
            9'h068, 9'h067, 9'h066, 9'h065,
            9'h064, 9'h063, 9'h062, 9'h061
        };
        #(CLOCK_PERIOD);
        dram_bucket_addr_wr = 19;
        dram_meta_in = {
            9'h078, 9'h077, 9'h076, 9'h075,
            9'h074, 9'h073, 9'h072, 9'h071
        };
        #(CLOCK_PERIOD);
        dram_meta_wr_en = 0;

        // read back the continuous write burst
        dram_meta_rd_en = 1;
        dram_bucket_addr_rd = 18;
        #(CLOCK_PERIOD);
        dram_bucket_addr_rd = 16;
        #(CLOCK_PERIOD);
        dram_bucket_addr_rd = 19;
        #(CLOCK_PERIOD);
        dram_bucket_addr_rd = 17;
        #(CLOCK_PERIOD);
        dram_meta_rd_en = 0;

        #(CLOCK_PERIOD);

        // same-cycle read and write
        dram_meta_wr_en = 1;
        dram_meta_rd_en = 1;
        dram_bucket_addr_wr = 0;
        dram_bucket_addr_rd = 0;
        dram_meta_in = {
            9'h088, 9'h087, 9'h086, 9'h085,
            9'h084, 9'h083, 9'h082, 9'h081
        };
        #(CLOCK_PERIOD);
        dram_bucket_addr_wr = 1;
        dram_bucket_addr_rd = 1;
        dram_meta_in = {
            9'h098, 9'h097, 9'h096, 9'h095,
            9'h094, 9'h093, 9'h092, 9'h091
        };
        #(CLOCK_PERIOD);
        dram_meta_wr_en = 0;
        dram_meta_rd_en = 0;

        #(CLOCK_PERIOD);

        // read after same-cycle accesses
        dram_meta_rd_en = 1;
        dram_bucket_addr_rd = 1;
        #(CLOCK_PERIOD);
        dram_bucket_addr_rd = 0;
        #(CLOCK_PERIOD);
        dram_meta_rd_en = 0;

        #(CLOCK_PERIOD);

        // write with enable gaps
        dram_meta_wr_en = 1;
        dram_bucket_addr_wr = 32;
        dram_meta_in = {
            9'h0A8, 9'h0A7, 9'h0A6, 9'h0A5,
            9'h0A4, 9'h0A3, 9'h0A2, 9'h0A1
        };
        #(CLOCK_PERIOD);
        dram_meta_wr_en = 0;
        #(CLOCK_PERIOD);
        dram_meta_wr_en = 1;
        dram_bucket_addr_wr = 33;
        dram_meta_in = {
            9'h0B8, 9'h0B7, 9'h0B6, 9'h0B5,
            9'h0B4, 9'h0B3, 9'h0B2, 9'h0B1
        };
        #(CLOCK_PERIOD);
        dram_meta_wr_en = 0;

        // read with enable gaps
        dram_meta_rd_en = 1;
        dram_bucket_addr_rd = 33;
        #(CLOCK_PERIOD);
        dram_meta_rd_en = 0;
        #(CLOCK_PERIOD);
        dram_meta_rd_en = 1;
        dram_bucket_addr_rd = 32;
        #(CLOCK_PERIOD);
        dram_meta_rd_en = 0;

        #1000;
        $finish;
    end

endmodule
