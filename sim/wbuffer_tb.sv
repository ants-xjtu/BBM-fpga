`timescale 1ns / 1ps

module wbuffer_tb (

);

    parameter DATA_WIDTH = 8;
    parameter ADDR_WIDTH = 4;
    parameter BATCH_SIZE = 4;
    localparam DEPTH = 1 << ADDR_WIDTH;
    localparam CLOCK_PERIOD = 10;

    // clock and reset
    reg clk;
    reg rst_n;

    // read port
    reg rd_en;
    reg [ADDR_WIDTH-1:0] r_addr;
    wire [DATA_WIDTH*BATCH_SIZE-1:0] r_data;

    // write port
    reg wr_en;
    reg [ADDR_WIDTH-1:0] w_addr;
    reg [DATA_WIDTH*BATCH_SIZE-1:0] w_data;

    // alloc port
    wire [ADDR_WIDTH-1:0] next_free_addr;
    reg alloc_en;

    // free port
    reg [ADDR_WIDTH-1:0] return_addr;
    reg free_en;

    // cnt
    wire [ADDR_WIDTH:0] allocated_wbuffer_cells;

    // start signal
    wire running;

    // debug
    wire [ADDR_WIDTH:0] d_free_slots;
    wire [DATA_WIDTH-1:0] d_r_data_0;
    wire [ADDR_WIDTH-1:0] d_r_addr;

    wbuffer #(
        .DATA_WIDTH(DATA_WIDTH),
        .ADDR_WIDTH(ADDR_WIDTH),
        .BATCH_SIZE(BATCH_SIZE)
    ) UUT (
        .d_free_slots(d_free_slots),
        .d_r_data_0(d_r_data_0),
        .d_r_addr(d_r_addr),
        .clk(clk),
        .rst_n(rst_n),
        .rd_en(rd_en),
        .r_addr(r_addr),
        .r_data(r_data),
        .wr_en(wr_en),
        .w_addr(w_addr),
        .w_data(w_data),
        .next_free_addr(next_free_addr),
        .alloc_en(alloc_en),
        .return_addr(return_addr),
        .free_en(free_en),
        .allocated_wbuffer_cells(allocated_wbuffer_cells),
        .running(running)
    );

    always begin
        clk = 1;
        #(CLOCK_PERIOD / 2);
        clk = 0;
        #(CLOCK_PERIOD / 2);
    end

    initial begin
        $dumpfile("wbuffer_tb.vcd");
        $dumpvars(0, wbuffer_tb);
    end

    initial begin
        rst_n = 0;
        rd_en = 0;
        r_addr = 0;
        wr_en = 0;
        w_addr = 0;
        w_data = 0;
        alloc_en = 0;
        return_addr = 0;
        free_en = 0;

        #11;
        rst_n = 1;

        wait (running);

        #(CLOCK_PERIOD * 2);

        // allocate and write first four entries
        alloc_en = 1;
        #(CLOCK_PERIOD);

        wr_en = 1;
        w_addr = 0;
        w_data = $urandom;
        #(CLOCK_PERIOD);

        w_addr = 1;
        w_data = $urandom;
        #(CLOCK_PERIOD);

        w_addr = 2;
        w_data = $urandom;
        #(CLOCK_PERIOD);

        alloc_en = 0;
        w_addr = 3;
        w_data = $urandom;
        #(CLOCK_PERIOD);

        wr_en = 0;

        // read back and free the first two entries
        rd_en = 1;
        free_en = 1;
        r_addr = 0;
        return_addr = 0;
        #(CLOCK_PERIOD);

        r_addr = 1;
        return_addr = 1;
        #(CLOCK_PERIOD);

        rd_en = 0;
        free_en = 0;

        // allocate again, expecting recycled addresses to re-enter free list tail
        alloc_en = 1;
        #(CLOCK_PERIOD);

        wr_en = 1;
        w_addr = 4;
        w_data = $urandom;
        #(CLOCK_PERIOD);

        alloc_en = 0;
        w_addr = 5;
        w_data = $urandom;
        #(CLOCK_PERIOD);

        wr_en = 0;

        // simultaneous allocate and free
        alloc_en = 1;
        rd_en = 1;
        free_en = 1;
        r_addr = 2;
        return_addr = 2;
        #(CLOCK_PERIOD);

        r_addr = 3;
        return_addr = 3;
        #(CLOCK_PERIOD);

        alloc_en = 0;
        rd_en = 0;
        free_en = 0;

        wr_en = 1;
        w_addr = 6;
        w_data = $urandom;
        #(CLOCK_PERIOD);

        w_addr = 7;
        w_data = $urandom;
        #(CLOCK_PERIOD);

        wr_en = 0;

        // fill several more entries
        alloc_en = 1;
        #(CLOCK_PERIOD);

        wr_en = 1;
        w_addr = 8;
        w_data = $urandom;
        #(CLOCK_PERIOD);
        w_addr = 9;
        w_data = $urandom;
        #(CLOCK_PERIOD);
        w_addr = 10;
        w_data = $urandom;
        #(CLOCK_PERIOD);
        w_addr = 11;
        w_data = $urandom;
        #(CLOCK_PERIOD);
        w_addr = 12;
        w_data = $urandom;
        #(CLOCK_PERIOD);
        w_addr = 13;
        w_data = $urandom;
        #(CLOCK_PERIOD);
        w_addr = 14;
        w_data = $urandom;
        #(CLOCK_PERIOD);

        alloc_en = 0;
        w_addr = 15;
        w_data = $urandom;
        #(CLOCK_PERIOD);
        wr_en = 0;

        // sparse reads
        rd_en = 1;
        free_en = 1;
        r_addr = 8;
        return_addr = 8;
        #(CLOCK_PERIOD);
        r_addr = 9;
        return_addr = 9;
        #(CLOCK_PERIOD);
        r_addr = 10;
        return_addr = 10;
        #(CLOCK_PERIOD);
        r_addr = 11;
        return_addr = 11;
        #(CLOCK_PERIOD);
        rd_en = 0;
        free_en = 0;

        // allocate more entries after frees
        alloc_en = 1;
        #(CLOCK_PERIOD);

        wr_en = 1;
        w_addr = 0;
        w_data = $urandom;
        #(CLOCK_PERIOD);
        w_addr = 1;
        w_data = $urandom;
        #(CLOCK_PERIOD);
        w_addr = 2;
        w_data = $urandom;
        #(CLOCK_PERIOD);
        w_addr = 3;
        w_data = $urandom;
        #(CLOCK_PERIOD);
        w_addr = 8;
        w_data = $urandom;
        #(CLOCK_PERIOD);

        alloc_en = 0;
        w_addr = 9;
        w_data = $urandom;
        #(CLOCK_PERIOD);
        wr_en = 0;

        // final read activity
        rd_en = 1;
        r_addr = 0;
        #(CLOCK_PERIOD);
        r_addr = 1;
        #(CLOCK_PERIOD);
        r_addr = 2;
        #(CLOCK_PERIOD);
        rd_en = 0;

        #1000;
        $finish;
    end

endmodule
