`timescale 1ns / 1ps

module dram_bucket_list_tb(

    );

    parameter DRAM_BUCKET_ADDR_WIDTH = 3;
    localparam DEPTH = 1 << DRAM_BUCKET_ADDR_WIDTH;

    // clock and reset
    reg clk;
    reg rst_n;
    // alloc port
    reg alloc_en;
    reg free_en;
    // free port
    wire [DRAM_BUCKET_ADDR_WIDTH-1:0] next_dram_bucket_addr;
    reg [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_bucket_addr_returned;
    // debug
    wire [DRAM_BUCKET_ADDR_WIDTH-1:0] d_dram_bucket_addr_tail;
    // start signal
    wire running;

    dram_bucket_list #(
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH)
    ) UUT (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // alloc port
        .alloc_en(alloc_en),
        .next_dram_bucket_addr(next_dram_bucket_addr),
        // free port
        .free_en(free_en),
        .dram_bucket_addr_returned(dram_bucket_addr_returned),
        // start signal
        .running(running),
        // debug
        .d_dram_bucket_addr_tail(d_dram_bucket_addr_tail)
    );

    always begin
        clk = 1;
        #5;
        clk = 0;
        #5;
    end

    initial begin
        $dumpfile("dram_bucket_list_tb.vcd");
        $dumpvars(0, dram_bucket_list_tb);
    end

    initial begin
        rst_n = 0;
        free_en = 0;
        alloc_en = 0;
        
        #11
        rst_n = 1;

        #100
        alloc_en = 1;

        #10
        alloc_en = 0;

        #10
        free_en = 1;
        dram_bucket_addr_returned = 0;

        #10
        free_en = 0;

        #10;
        repeat (DEPTH) begin
            alloc_en = 1;
            #10
            alloc_en = 0;
            #30;
        end
        alloc_en = 0;

        repeat (DEPTH) begin
            free_en = 1;
            dram_bucket_addr_returned += 1;
            #10;
        end
        free_en = 0;

        // #10;
        // alloc_en = 1;

        // #10
        // alloc_en = 0;

        // #10
        // free_en = 1;
        // dram_bucket_addr_returned = 1;

        // #10
        // dram_bucket_addr_returned = 2;

        // #10
        // alloc_en = 0;
        // dram_bucket_addr_returned = 3;

        // #10
        // dram_bucket_addr_returned = 4;

        // #10
        // free_en = 0;

        #10
        repeat (DEPTH) begin
            alloc_en = 1;
            #10;
            free_en = 1;
            alloc_en = 0;
            dram_bucket_addr_returned += 1;
            #10;
            free_en = 0;
            #20; 
        end

        #1000;
        $finish;
    end

endmodule
