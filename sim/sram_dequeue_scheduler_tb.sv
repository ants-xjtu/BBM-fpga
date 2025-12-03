`timescale 1ns / 1ps

module sram_dequeue_scheduler_tb (
    
);

    parameter PORT_WIDTH = 4;
    parameter CELL_NUM_WIDTH = 5;
    parameter SRAM_ADDR_WIDTH = 8;
    parameter PREFETCH_ADDR_WIDTH = 8;
    parameter CELL_ID_WIDTH = 8;
    parameter PACKED_CELL_NUM = 6;
    parameter WBUFFER_ADDR_WIDTH = 3;
    parameter READ_DATA_FIFO_DEPTH = 8;

    // clock and reset
    reg clk;
    reg rst_n;
    // sram to tx dequeue
    reg sram_read_to_tx_in;
    reg [PORT_WIDTH-1:0] sram_dequeue_tx_port;
    reg [SRAM_ADDR_WIDTH-1:0] sram_dequeue_tx_start_buffer;
    reg [PREFETCH_ADDR_WIDTH-1:0] sram_dequeue_tx_prefetch_buffer;
    reg [CELL_ID_WIDTH-1:0] sram_dequeue_tx_cell_id;
    reg sram_read_to_tx_first;
    reg sram_dequeue_tx;
    wire sram_read_to_tx_rd;
    // sram to dram dequeue
    reg sram_read_to_dram_in;
    reg [PORT_WIDTH-1:0] sram_dequeue_dram_port;
    reg [SRAM_ADDR_WIDTH-1:0] sram_dequeue_dram_start_buffer;
    reg sram_read_to_dram_first;
    reg sram_dequeue_dram;
    wire sram_read_to_dram_rd;
    // sram read req out
    wire sram_dequeue;
    wire [PORT_WIDTH-1:0] sram_dequeue_port_out;
    wire [PREFETCH_ADDR_WIDTH-1:0] sram_dequeue_prefetch_buffer_out;
    wire [CELL_ID_WIDTH-1:0] sram_dequeue_cell_id_out;
    wire sram_read_to_dram_out;
    wire sram_read_to_tx_out;
    wire [SRAM_ADDR_WIDTH-1:0] sram_read_addr;
    wire sram_read_first;
    // credit
    reg increase_wbuffer_credit;
    reg increase_cell_tx_fifo_credit;
    // start signal
    wire running;
    // debug
    wire [WBUFFER_ADDR_WIDTH:0] d_wbuffer_balance;
    wire [CELL_NUM_WIDTH-1:0] d_wbuffer_credit_req;
    wire [$clog2(READ_DATA_FIFO_DEPTH):0] d_cell_tx_fifo_balance;
    wire [CELL_NUM_WIDTH-1:0] d_cell_tx_credit_req;
    
    sram_dequeue_scheduler #(
        .PORT_WIDTH(PORT_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .SRAM_ADDR_WIDTH(SRAM_ADDR_WIDTH),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .CELL_ID_WIDTH(CELL_ID_WIDTH),
        .PACKED_CELL_NUM(PACKED_CELL_NUM),
        .WBUFFER_ADDR_WIDTH(WBUFFER_ADDR_WIDTH),
        .READ_DATA_FIFO_DEPTH(READ_DATA_FIFO_DEPTH)
    ) UUT (
        // debug
        .d_wbuffer_balance(d_wbuffer_balance),
        .d_wbuffer_credit_req(d_wbuffer_credit_req),
        .d_cell_tx_fifo_balance(d_cell_tx_fifo_balance),
        .d_cell_tx_credit_req(d_cell_tx_credit_req),
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // sram to tx dequeue
        .sram_read_to_tx_in(sram_read_to_tx_in),
        .sram_dequeue_tx_port(sram_dequeue_tx_port),
        .sram_dequeue_tx_start_buffer(sram_dequeue_tx_start_buffer),
        .sram_dequeue_tx_prefetch_buffer(sram_dequeue_tx_prefetch_buffer),
        .sram_dequeue_tx_cell_id(sram_dequeue_tx_cell_id),
        .sram_read_to_tx_first(sram_read_to_tx_first),
        .sram_dequeue_tx(sram_dequeue_tx),
        .sram_read_to_tx_rd(sram_read_to_tx_rd),
        // sram to dram dequeue
        .sram_read_to_dram_in(sram_read_to_dram_in),
        .sram_dequeue_dram_port(sram_dequeue_dram_port),
        .sram_dequeue_dram_start_buffer(sram_dequeue_dram_start_buffer),
        .sram_read_to_dram_first(sram_read_to_dram_first),
        .sram_dequeue_dram(sram_dequeue_dram),
        .sram_read_to_dram_rd(sram_read_to_dram_rd),
        // sram read req out
        .sram_dequeue(sram_dequeue),
        .sram_dequeue_port_out(sram_dequeue_port_out),
        .sram_dequeue_prefetch_buffer_out(sram_dequeue_prefetch_buffer_out),
        .sram_dequeue_cell_id_out(sram_dequeue_cell_id_out),
        .sram_read_to_dram_out(sram_read_to_dram_out),
        .sram_read_to_tx_out(sram_read_to_tx_out),
        .sram_read_addr(sram_read_addr),
        .sram_read_first(sram_read_first),
        .sram_read_rd(1'b1),
        // credit
        .increase_cell_tx_fifo_credit(increase_cell_tx_fifo_credit),
        .increase_wbuffer_credit(increase_wbuffer_credit),
        // start signal
        .running(running)
    );

    always begin
        clk = 1;
        #5;
        clk = 0;
        #5;
    end

    initial begin
        $dumpfile("sram_dequeue_scheduler_tb.vcd");
        $dumpvars(0, sram_dequeue_scheduler_tb);
    end

    initial begin
        rst_n = 0;
        sram_read_to_tx_in = 0;
        sram_read_to_tx_first = 0;
        sram_dequeue_tx = 0;

        sram_read_to_dram_in = 0;
        sram_read_to_dram_first = 0;
        sram_dequeue_dram = 0;

        increase_cell_tx_fifo_credit = 0;
        increase_wbuffer_credit = 0;

        #11;
        rst_n = 1;

        #10;
        fork
            // sram to tx
            begin
                // cell read 1
                sram_read_to_tx_in = 1;
                sram_read_to_tx_first = 1;
                sram_dequeue_tx_port = 0;
                sram_dequeue_tx_start_buffer = 0;
                sram_dequeue_tx_prefetch_buffer = 0;
                sram_dequeue_tx_cell_id = 0;
                sram_dequeue_tx = 0;

                // cell read 2
                #10
                sram_read_to_tx_in = 1;
                sram_read_to_tx_first = 0;
                sram_dequeue_tx_port = 0;
                sram_dequeue_tx_start_buffer = 0;
                sram_dequeue_tx_prefetch_buffer = 1;
                sram_dequeue_tx_cell_id = 1;
                sram_dequeue_tx = 0;

                // cell read 3
                #10
                sram_read_to_tx_in = 1;
                sram_read_to_tx_first = 0;
                sram_dequeue_tx_port = 0;
                sram_dequeue_tx_start_buffer = 0;
                sram_dequeue_tx_prefetch_buffer = 2;
                sram_dequeue_tx_cell_id = 2;
                sram_dequeue_tx = 1;

                #10
                sram_read_to_tx_in = 0;
                sram_read_to_tx_first = 0;
                sram_dequeue_tx = 0;

                // cell read 4
                #60;
                sram_read_to_tx_in = 1;
                sram_read_to_tx_first = 1;
                sram_dequeue_tx_port = 2;
                sram_dequeue_tx_start_buffer = 9;
                sram_dequeue_tx_prefetch_buffer = 9;
                sram_dequeue_tx_cell_id = 9;
                sram_dequeue_tx = 0;

                // cell read 5
                #10;
                sram_read_to_tx_in = 1;
                sram_read_to_tx_first = 0;
                sram_dequeue_tx_port = 2;
                sram_dequeue_tx_start_buffer = 9;
                sram_dequeue_tx_prefetch_buffer = 10;
                sram_dequeue_tx_cell_id = 10;
                sram_dequeue_tx = 0;

                // cell read 6
                #40;
                sram_read_to_tx_in = 1;
                sram_read_to_tx_first = 0;
                sram_dequeue_tx_port = 2;
                sram_dequeue_tx_start_buffer = 9;
                sram_dequeue_tx_prefetch_buffer = 11;
                sram_dequeue_tx_cell_id = 11;
                sram_dequeue_tx = 1;

                #10;
                sram_read_to_tx_in = 0;
                sram_read_to_tx_first = 0;
                sram_dequeue_tx = 0;

                // cell read 7
                #20;
                sram_read_to_tx_in = 1;
                sram_read_to_tx_first = 1;
                sram_dequeue_tx_port = 1;
                sram_dequeue_tx_start_buffer = 20;
                sram_dequeue_tx_prefetch_buffer = 20;
                sram_dequeue_tx_cell_id = 20;
                sram_dequeue_tx = 0;

                #50;
                sram_read_to_tx_in = 1;
                sram_read_to_tx_first = 0;
                sram_dequeue_tx_port = 1;
                sram_dequeue_tx_start_buffer = 20;
                sram_dequeue_tx_prefetch_buffer = 21;
                sram_dequeue_tx_cell_id = 21;
                sram_dequeue_tx = 0;

                #50;
                sram_read_to_tx_in = 1;
                sram_read_to_tx_first = 0;
                sram_dequeue_tx_port = 1;
                sram_dequeue_tx_start_buffer = 22;
                sram_dequeue_tx_prefetch_buffer = 22;
                sram_dequeue_tx_cell_id = 22;
                sram_dequeue_tx = 1;

                #10;
                sram_read_to_tx_in = 0;
                sram_read_to_tx_first = 0;
                sram_dequeue_tx = 0;
            end

            // sram to dram
            begin
                // first batch
                #60;
                sram_read_to_dram_in = 1;
                sram_read_to_dram_first = 1;
                sram_dequeue_dram_port = 1;
                sram_dequeue_dram_start_buffer = 3;
                sram_dequeue_dram = 0;
                #10;
                sram_read_to_dram_in = 1;
                sram_read_to_dram_first = 0;
                sram_dequeue_dram_port = 1;
                sram_dequeue_dram_start_buffer = 3;
                sram_dequeue_dram = 0;
                #10;
                sram_read_to_dram_in = 1;
                sram_read_to_dram_first = 0;
                sram_dequeue_dram_port = 1;
                sram_dequeue_dram_start_buffer = 3;
                sram_dequeue_dram = 1;
                #10;
                sram_read_to_dram_in = 1;
                sram_read_to_dram_first = 1;
                sram_dequeue_dram_port = 1;
                sram_dequeue_dram_start_buffer = 6;
                sram_dequeue_dram = 0;
                #10;
                sram_read_to_dram_in = 1;
                sram_read_to_dram_first = 0;
                sram_dequeue_dram_port = 1;
                sram_dequeue_dram_start_buffer = 6;
                sram_dequeue_dram = 0;
                #10;
                sram_read_to_dram_in = 1;
                sram_read_to_dram_first = 0;
                sram_dequeue_dram_port = 1;
                sram_dequeue_dram_start_buffer = 6;
                sram_dequeue_dram = 1;

                // second batch
                #10;
                sram_read_to_dram_in = 1;
                sram_read_to_dram_first = 1;
                sram_dequeue_dram_port = 3;
                sram_dequeue_dram_start_buffer = 12;
                sram_dequeue_dram = 0;
                #80;
                sram_read_to_dram_in = 1;
                sram_read_to_dram_first = 0;
                sram_dequeue_dram_port = 3;
                sram_dequeue_dram_start_buffer = 12;
                sram_dequeue_dram = 0;
                #10;
                sram_read_to_dram_in = 1;
                sram_read_to_dram_first = 0;
                sram_dequeue_dram_port = 3;
                sram_dequeue_dram_start_buffer = 12;
                sram_dequeue_dram = 1;
                #10;
                sram_read_to_dram_in = 1;
                sram_read_to_dram_first = 1;
                sram_dequeue_dram_port = 3;
                sram_dequeue_dram_start_buffer = 15;
                sram_dequeue_dram = 0;
                #10;
                sram_read_to_dram_in = 1;
                sram_read_to_dram_first = 0;
                sram_dequeue_dram_port = 3;
                sram_dequeue_dram_start_buffer = 15;
                sram_dequeue_dram = 0;
                #10;
                sram_read_to_dram_in = 1;
                sram_read_to_dram_first = 0;
                sram_dequeue_dram_port = 3;
                sram_dequeue_dram_start_buffer = 15;
                sram_dequeue_dram = 1;
                #10;
                sram_read_to_dram_in = 0;
                sram_read_to_dram_first = 0;
                sram_dequeue_dram = 0;
            end

            begin
                #120;
                repeat (6) begin
                    increase_wbuffer_credit = 1;
                    #10;
                    increase_wbuffer_credit = 0;
                    #10;
                end
            end

            begin
                #200;
                increase_cell_tx_fifo_credit = 1;
                #30;
                increase_cell_tx_fifo_credit = 0;
            end
        join
    end

endmodule