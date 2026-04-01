`timescale 1ns / 1ps

module prefetch_buffer_tb (

);

    parameter DATA_WIDTH = 8;
    parameter ADDR_WIDTH = 4;
    localparam CLOCK_PERIOD = 10;

    // clock and reset
    reg clk;
    reg rst_n;

    // read port
    reg rd_en;
    reg [ADDR_WIDTH-1:0] r_addr;
    wire [DATA_WIDTH-1:0] r_data;

    // write port
    reg wr_en;
    reg [ADDR_WIDTH-1:0] w_addr;
    reg [DATA_WIDTH-1:0] w_data;

    // alloc port
    wire [ADDR_WIDTH-1:0] next_free_addr;
    reg alloc_en;

    // free port
    reg [ADDR_WIDTH-1:0] return_addr;
    reg free_en;
    wire [ADDR_WIDTH-1:0] next_allocated_addr;

    // start signal
    wire running;

    prefetch_buffer #(
        .DATA_WIDTH(DATA_WIDTH),
        .ADDR_WIDTH(ADDR_WIDTH)
    ) UUT (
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
        .next_allocated_addr(next_allocated_addr),
        .running(running)
    );

    always begin
        clk = 1;
        #(CLOCK_PERIOD / 2);
        clk = 0;
        #(CLOCK_PERIOD / 2);
    end

    initial begin
        $dumpfile("prefetch_buffer_tb.vcd");
        $dumpvars(0, prefetch_buffer_tb);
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

        // allocate first group of four entries
        alloc_en = 1;
        #(CLOCK_PERIOD);
        #(CLOCK_PERIOD);
        #(CLOCK_PERIOD);
        #(CLOCK_PERIOD);
        alloc_en = 0;

        // write first group of four entries
        wr_en = 1;
        w_addr = 0;
        w_data = 8'h11;
        #(CLOCK_PERIOD);
        w_addr = 1;
        w_data = 8'h22;
        #(CLOCK_PERIOD);
        w_addr = 2;
        w_data = 8'h33;
        #(CLOCK_PERIOD);
        w_addr = 3;
        w_data = 8'h44;
        #(CLOCK_PERIOD);
        wr_en = 0;

        // allocate second group of four entries
        alloc_en = 1;
        #(CLOCK_PERIOD);
        #(CLOCK_PERIOD);
        #(CLOCK_PERIOD);
        #(CLOCK_PERIOD);
        alloc_en = 0;

        // write second group of four entries
        wr_en = 1;
        w_addr = 4;
        w_data = 8'h51;
        #(CLOCK_PERIOD);
        w_addr = 5;
        w_data = 8'h52;
        #(CLOCK_PERIOD);
        w_addr = 6;
        w_data = 8'h53;
        #(CLOCK_PERIOD);
        w_addr = 7;
        w_data = 8'h54;
        #(CLOCK_PERIOD);
        wr_en = 0;

        // read and free single addresses in sync, out of order
        rd_en = 1;
        free_en = 1;
        r_addr = 2;
        return_addr = 2;
        #(CLOCK_PERIOD);
        r_addr = 0;
        return_addr = 0;
        #(CLOCK_PERIOD);
        r_addr = 3;
        return_addr = 3;
        #(CLOCK_PERIOD);
        r_addr = 1;
        return_addr = 1;
        #(CLOCK_PERIOD);
        rd_en = 0;
        free_en = 0;

        // allocate third group of four entries
        alloc_en = 1;
        #(CLOCK_PERIOD);
        #(CLOCK_PERIOD);
        #(CLOCK_PERIOD);
        #(CLOCK_PERIOD);
        alloc_en = 0;

        // write third group of four entries
        wr_en = 1;
        w_addr = 8;
        w_data = 8'hA1;
        #(CLOCK_PERIOD);
        w_addr = 9;
        w_data = 8'hA2;
        #(CLOCK_PERIOD);
        w_addr = 10;
        w_data = 8'hA3;
        #(CLOCK_PERIOD);
        w_addr = 11;
        w_data = 8'hA4;
        #(CLOCK_PERIOD);
        wr_en = 0;

        // allocate fourth group of four entries
        alloc_en = 1;
        #(CLOCK_PERIOD);
        #(CLOCK_PERIOD);
        #(CLOCK_PERIOD);
        #(CLOCK_PERIOD);
        alloc_en = 0;

        // write fourth group of four entries
        wr_en = 1;
        w_addr = 12;
        w_data = 8'hB1;
        #(CLOCK_PERIOD);
        w_addr = 13;
        w_data = 8'hB2;
        #(CLOCK_PERIOD);
        w_addr = 14;
        w_data = 8'hB3;
        #(CLOCK_PERIOD);
        w_addr = 15;
        w_data = 8'hB4;
        #(CLOCK_PERIOD);
        wr_en = 0;

        // read and free another out-of-order group, read/free must stay aligned
        rd_en = 1;
        free_en = 1;
        r_addr = 6;
        return_addr = 6;
        #(CLOCK_PERIOD);
        r_addr = 4;
        return_addr = 4;
        #(CLOCK_PERIOD);
        r_addr = 7;
        return_addr = 7;
        #(CLOCK_PERIOD);
        r_addr = 5;
        return_addr = 5;
        #(CLOCK_PERIOD);
        rd_en = 0;
        free_en = 0;

        // allocate fifth group of four entries
        alloc_en = 1;
        #(CLOCK_PERIOD);
        #(CLOCK_PERIOD);
        #(CLOCK_PERIOD);
        #(CLOCK_PERIOD);
        alloc_en = 0;

        // write fifth group of four entries
        wr_en = 1;
        w_addr = 0;
        w_data = 8'hC1;
        #(CLOCK_PERIOD);
        w_addr = 1;
        w_data = 8'hC2;
        #(CLOCK_PERIOD);
        w_addr = 2;
        w_data = 8'hC3;
        #(CLOCK_PERIOD);
        w_addr = 3;
        w_data = 8'hC4;
        #(CLOCK_PERIOD);
        wr_en = 0;

        // final out-of-order read/free sequence
        rd_en = 1;
        free_en = 1;
        return_addr = 8;
        r_addr = 8;
        #(CLOCK_PERIOD);
        return_addr = 10;
        r_addr = 10;
        #(CLOCK_PERIOD);
        r_addr = 9;
        return_addr = 9;
        #(CLOCK_PERIOD);
        r_addr = 11;
        return_addr = 11;
        #(CLOCK_PERIOD);
        rd_en = 0;
        free_en = 0;

        #1000;
        $finish;
    end

endmodule
