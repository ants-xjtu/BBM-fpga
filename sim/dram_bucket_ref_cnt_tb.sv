`timescale 1ns / 1ps

module dram_bucket_ref_cnt_tb (

);
    
    parameter DRAM_BUCKET_ADDR_WIDTH = 3;
    parameter CELL_NUM_WIDTH = 5;
    parameter PACKED_CELL_NUM = 5;

    // clock and reset
    reg clk;
    reg rst_n;
    // update ref cnt
    reg ref_cnt_update_en;
    reg [DRAM_BUCKET_ADDR_WIDTH-1:0] ref_cnt_update_addr;
    // free en
    wire free_dram_bucket;
    wire [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_bucket_addr_returned;
    // start signal
    wire running;
    // debug
    wire [CELL_NUM_WIDTH-1:0] d_ref_cnt_read;

    dram_bucket_ref_cnt #(
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .PACKED_CELL_NUM(PACKED_CELL_NUM)
    ) UUT (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // update ref cnt
        .ref_cnt_update_en(ref_cnt_update_en),
        .ref_cnt_update_addr(ref_cnt_update_addr),
        // free en
        .free_dram_bucket(free_dram_bucket),
        .dram_bucket_addr_returned(dram_bucket_addr_returned),
        // start signal
        .running(running),
        // debug
        .d_ref_cnt_read(d_ref_cnt_read)
    );

    always begin
        clk = 1;
        #5;
        clk = 0;
        #5;
    end

    initial begin
        $dumpfile("dram_bucket_ref_cnt_tb.vcd");
        $dumpvars(0, dram_bucket_ref_cnt_tb);
    end

    initial begin
        rst_n = 0;
        ref_cnt_update_en = 0;
        ref_cnt_update_addr = 0;

        #11
        rst_n = 1;

        #100
        repeat(PACKED_CELL_NUM) begin
            ref_cnt_update_en = 1;
            ref_cnt_update_addr = 3;
            #10;
        end
        ref_cnt_update_en = 0;

        #40
        repeat(PACKED_CELL_NUM) begin
            ref_cnt_update_en = 1;
            ref_cnt_update_addr = 7;
            #10;
            ref_cnt_update_en = 0;
            #10;
        end
        ref_cnt_update_en = 0;

        #40
        repeat(PACKED_CELL_NUM) begin
            ref_cnt_update_en = 1;
            ref_cnt_update_addr = 5;
            #10;
            ref_cnt_update_en = 0;
            #20;
        end
        ref_cnt_update_en = 0;

        #40
        repeat(PACKED_CELL_NUM) begin
            ref_cnt_update_en = 1;
            ref_cnt_update_addr = 1;
            #10;
            ref_cnt_update_en = 1;
            ref_cnt_update_addr = 6;
            #10;
        end
        ref_cnt_update_en = 0;

        #40
        repeat(PACKED_CELL_NUM) begin
            ref_cnt_update_en = 1;
            ref_cnt_update_addr = 0;
            #10;
            ref_cnt_update_en = 1;
            ref_cnt_update_addr = 2;
            #10;
            ref_cnt_update_en = 1;
            ref_cnt_update_addr = 4;
            #10
            ref_cnt_update_en = 1;
            ref_cnt_update_addr = 6;
            #10;
        end
        ref_cnt_update_en = 0;

    end

endmodule