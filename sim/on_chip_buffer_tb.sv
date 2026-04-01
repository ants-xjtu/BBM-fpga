`timescale 1ns / 1ps

module on_chip_buffer_tb (

);

    parameter DATA_WIDTH = 4;
    parameter ADDR_WIDTH = 4;
    localparam DEPTH = 1 << ADDR_WIDTH;
    localparam CLOCK_PERIOD = 10;

    // clock and reset
    reg clk;
    reg rst_n;

    // alloc port
    wire [ADDR_WIDTH-1:0] next_free_addr;
    reg alloc_en;

    // free port
    reg [ADDR_WIDTH-1:0] return_addr;
    reg free_en;
    wire [ADDR_WIDTH-1:0] next_allocated_addr;

    // start signal
    wire running;


    on_chip_buffer #(
        .DATA_WIDTH(DATA_WIDTH),
        .ADDR_WIDTH(ADDR_WIDTH)
    ) UUT (
        .clk(clk),
        .rst_n(rst_n),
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
        $dumpfile("on_chip_buffer_tb.vcd");
        $dumpvars(0, on_chip_buffer_tb);
    end

    initial begin
        rst_n = 0;
        alloc_en = 0;
        return_addr = 0;
        free_en = 0;

        #11;
        rst_n = 1;

        wait (running);

        #(CLOCK_PERIOD * 2);

        // allocate first four entries
        alloc_en = 1;
        #(CLOCK_PERIOD);
        #(CLOCK_PERIOD);
        #(CLOCK_PERIOD);
        #(CLOCK_PERIOD);
        alloc_en = 0;

        // free the first two entries and observe allocated list lookup
        free_en = 1;
        return_addr = 0;
        #(CLOCK_PERIOD);
        return_addr = 1;
        #(CLOCK_PERIOD);
        free_en = 0;

        // allocate again after two frees
        alloc_en = 1;
        #(CLOCK_PERIOD);
        #(CLOCK_PERIOD);
        alloc_en = 0;

        // simultaneous allocate and free
        alloc_en = 1;
        free_en = 1;
        return_addr = 2;
        #(CLOCK_PERIOD);
        return_addr = 3;
        #(CLOCK_PERIOD);
        alloc_en = 0;
        free_en = 0;

        // fill several more entries
        repeat (8) begin
            alloc_en = 1;
            #(CLOCK_PERIOD);
        end
        alloc_en = 0;

        // free a burst of entries
        free_en = 1;
        return_addr = 4;
        #(CLOCK_PERIOD);
        return_addr = 5;
        #(CLOCK_PERIOD);
        return_addr = 6;
        #(CLOCK_PERIOD);
        return_addr = 7;
        #(CLOCK_PERIOD);
        free_en = 0;

        // allocate more entries after frees
        repeat (6) begin
            alloc_en = 1;
            #(CLOCK_PERIOD);
        end
        alloc_en = 0;

        // final free activity to exercise next_allocated_addr
        free_en = 1;
        return_addr = 8;
        #(CLOCK_PERIOD);
        return_addr = 9;
        #(CLOCK_PERIOD);
        return_addr = 10;
        #(CLOCK_PERIOD);
        free_en = 0;

        #1000;
        $finish;
    end

endmodule
