`timescale 1ns / 1ps

module fwft_fifo_tb(

    );

    parameter DATA_WIDTH = 8;
    parameter DEPTH = 8;

    // clock and reset
    reg clk;
    reg rst_n;
    // write ports
    reg [DATA_WIDTH-1:0] wdata;
    reg wdata_valid;
    wire wdata_rd;
    // read ports
    wire [DATA_WIDTH-1:0] rdata;
    wire rdata_valid;
    reg rdata_rd;
    // debug
    wire [$clog2(DEPTH):0] d_cnt;
    // stat
    wire [$clog2(DEPTH):0] free_slots;
    // start signal
    wire running;

    fwft_fifo #(
        .DATA_WIDTH(DATA_WIDTH),
        .DEPTH(DEPTH)
    ) UUT (
        .clk(clk),
        .rst_n(rst_n),
        .wdata_valid(wdata_valid),
        .wdata(wdata),
        .wdata_rd(wdata_rd),
        .rdata_rd(rdata_rd),
        .rdata(rdata),
        .rdata_valid(rdata_valid),
        .free_slots(free_slots),
        .d_cnt(d_cnt),
        .running(running)
    );

    always begin
        clk = 1;
        #5;
        clk = 0;
        #5;
    end

    initial begin
        $dumpfile("fwft_fifo_tb.vcd");
        $dumpvars(0, fwft_fifo_tb);
    end

    initial begin
        wdata = 100;
        rst_n = 1'b0;
        wdata_valid = 0;
        rdata_rd = 0;

        #11;
        rst_n = 1'b1;
        
        #10;
        // test fwft
        wdata_valid = 1;
        wdata += 1;

        #10
        wdata_valid = 0;

        #10
        wdata_valid = 1;
        wdata += 1;

        #10;
        // test read
        rdata_rd = 1;
        wdata_valid = 0;

        #10
        wdata_valid = 1;
        wdata += 1;

        #10
        wdata_valid = 1;
        wdata += 1;

        #10
        wdata_valid = 0;

        // test continuous write
        #20
        rdata_rd = 0;
        repeat(DEPTH + 2) begin
            wdata_valid = 1;
            wdata += 1;
            #10;
        end

        // test continuous read
        wdata_valid = 0;
        rdata_rd = 1;

        #200
        repeat(DEPTH + 1) begin
            wdata_valid = 1;
            wdata += 1;
            #10;
        end

        wdata_valid = 0;

        #20
        rdata_rd = 0;
        repeat(DEPTH + 1) begin
            wdata_valid = 1;
            wdata += 1;
            #10;
            wdata_valid = 0;
            rdata_rd = 1;
            #10;
            rdata_rd = 0;
        end

        #1000;

        $finish;
    end

endmodule