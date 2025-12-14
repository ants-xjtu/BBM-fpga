`timescale 1ns / 1ps

module sram_dequeue_tb (

);

    parameter PORT_NUM = 4;
    parameter PORT_WIDTH = 4;
    parameter CELL_NUM_WIDTH = 5;
    parameter SRAM_ADDR_WIDTH = 4;
    parameter SRAM_READ_REQ_FIFO_DEPTH = 8;
    parameter PREFETCH_ADDR_WIDTH = 8;
    parameter CELL_ID_WIDTH = 8;
    parameter PACKED_CELL_NUM = 6;
    parameter WBUFFER_ADDR_WIDTH = 3;
    parameter READ_DATA_FIFO_DEPTH = 8;

    // clock and reset
    reg clk;
    reg rst_n;
    // sram dequeue
    reg sram_read_to_tx_in;
    reg [PORT_WIDTH-1:0] sram_dequeue_tx_port_in;
    reg [SRAM_ADDR_WIDTH-1:0] sram_dequeue_tx_start_buffer_in;
    reg [PREFETCH_ADDR_WIDTH-1:0] sram_dequeue_tx_prefetch_buffer_in;
    reg [CELL_ID_WIDTH-1:0] sram_dequeue_tx_cell_id_in;
    reg sram_read_to_tx_first_in;
    reg sram_dequeue_tx_in;
    reg sram_read_to_dram_in;
    reg [PORT_WIDTH-1:0] sram_dequeue_dram_port_in;
    reg [SRAM_ADDR_WIDTH-1:0] sram_dequeue_dram_start_buffer_in;
    reg sram_read_to_dram_first_in;
    reg sram_dequeue_dram_in;
    wire sram_read_to_dram_rd_in;
    // sram read req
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
    // stat
    wire [WBUFFER_ADDR_WIDTH:0] wbuffer_usage;
    // start signal
    wire running;
    // debug
    wire [WBUFFER_ADDR_WIDTH:0] d_wbuffer_balance;
    wire [CELL_NUM_WIDTH-1:0] d_wbuffer_credit_req;
    wire [$clog2(READ_DATA_FIFO_DEPTH):0] d_cell_tx_fifo_balance;
    wire [CELL_NUM_WIDTH-1:0] d_cell_tx_credit_req;
    wire d_decrease_wbuffer_credit;
    wire d_decrease_cell_tx_credit;

    sram_dequeue #(
        .PORT_NUM(PORT_NUM),
        .PORT_WIDTH(PORT_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .SRAM_ADDR_WIDTH(SRAM_ADDR_WIDTH),
        .SRAM_READ_REQ_FIFO_DEPTH(SRAM_READ_REQ_FIFO_DEPTH),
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
        .d_decrease_wbuffer_credit(d_decrease_wbuffer_credit),
        .d_decrease_cell_tx_credit(d_decrease_cell_tx_credit),
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // sram dequeue
        .sram_read_to_tx_in(sram_read_to_tx_in),
        .sram_dequeue_tx_port_in(sram_dequeue_tx_port_in),
        .sram_dequeue_tx_start_buffer_in(sram_dequeue_tx_start_buffer_in),
        .sram_dequeue_tx_prefetch_buffer_in(sram_dequeue_tx_prefetch_buffer_in),
        .sram_dequeue_tx_cell_id_in(sram_dequeue_tx_cell_id_in),
        .sram_read_to_tx_first_in(sram_read_to_tx_first_in),
        .sram_dequeue_tx_in(sram_dequeue_tx_in),
        .sram_read_to_dram_in(sram_read_to_dram_in),
        .sram_dequeue_dram_port_in(sram_dequeue_dram_port_in),
        .sram_dequeue_dram_start_buffer_in(sram_dequeue_dram_start_buffer_in),
        .sram_read_to_dram_first_in(sram_read_to_dram_first_in),
        .sram_dequeue_dram_in(sram_dequeue_dram_in),
        .sram_read_to_dram_rd_in(sram_read_to_dram_rd_in),
        // sram read req
        .sram_dequeue(sram_dequeue),
        .sram_dequeue_port_out(sram_dequeue_port_out),
        .sram_dequeue_prefetch_buffer_out(sram_dequeue_prefetch_buffer_out),
        .sram_dequeue_cell_id_out(sram_dequeue_cell_id_out),
        .sram_read_to_dram_out(sram_read_to_dram_out),
        .sram_read_to_tx_out(sram_read_to_tx_out),
        .sram_read_addr(sram_read_addr),
        .sram_read_first(sram_read_first),
        // credit
        .increase_wbuffer_credit(increase_wbuffer_credit),
        .increase_cell_tx_fifo_credit(increase_cell_tx_fifo_credit),
        // stat
        .wbuffer_usage(wbuffer_usage),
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
        $dumpfile("sram_dequeue_tb.vcd");
        $dumpvars(0, sram_dequeue_tb);
    end

    initial begin
        rst_n = 0;

        sram_read_to_tx_in = 0;
        sram_read_to_tx_first_in = 0;
        sram_dequeue_tx_in = 0;

        sram_read_to_dram_in = 0;
        sram_read_to_dram_first_in = 0;
        sram_dequeue_dram_in = 0;

        increase_cell_tx_fifo_credit = 0;
        increase_wbuffer_credit = 0;

        #11;
        rst_n = 1;

        #20
        fork
            // sram to tx
            begin
                sram_read_to_tx_in = 1;
                sram_read_to_tx_first_in = 1;
                sram_dequeue_tx_port_in = 0;
                sram_dequeue_tx_start_buffer_in = 0;
                sram_dequeue_tx_prefetch_buffer_in = 0;
                sram_dequeue_tx_cell_id_in = 0;
                sram_dequeue_tx_in = 0;

                #10
                sram_read_to_tx_in = 1;
                sram_read_to_tx_first_in = 0;
                sram_dequeue_tx_port_in = 0;
                sram_dequeue_tx_start_buffer_in = 0;
                sram_dequeue_tx_prefetch_buffer_in = 1;
                sram_dequeue_tx_cell_id_in = 1;
                sram_dequeue_tx_in = 0;

                #10
                sram_read_to_tx_in = 1;
                sram_read_to_tx_first_in = 0;
                sram_dequeue_tx_port_in = 0;
                sram_dequeue_tx_start_buffer_in = 0;
                sram_dequeue_tx_prefetch_buffer_in = 2;
                sram_dequeue_tx_cell_id_in = 2;
                sram_dequeue_tx_in = 1;

                #10
                sram_read_to_tx_in = 0;

                #60;
                sram_read_to_tx_in = 1;
                sram_read_to_tx_first_in = 1;
                sram_dequeue_tx_port_in = 2;
                sram_dequeue_tx_start_buffer_in = 9;
                sram_dequeue_tx_prefetch_buffer_in = 9;
                sram_dequeue_tx_cell_id_in = 9;
                sram_dequeue_tx_in = 0;

                #10;
                sram_read_to_tx_in = 1;
                sram_read_to_tx_first_in = 0;
                sram_dequeue_tx_port_in = 2;
                sram_dequeue_tx_start_buffer_in = 9;
                sram_dequeue_tx_prefetch_buffer_in = 10;
                sram_dequeue_tx_cell_id_in = 10;
                sram_dequeue_tx_in = 0;

                #10;
                sram_read_to_tx_in = 1;
                sram_read_to_tx_first_in = 0;
                sram_dequeue_tx_port_in = 2;
                sram_dequeue_tx_start_buffer_in = 9;
                sram_dequeue_tx_prefetch_buffer_in = 11;
                sram_dequeue_tx_cell_id_in = 11;
                sram_dequeue_tx_in = 1;

                #10;
                sram_read_to_tx_in = 0;

            end

            // sram to dram
            begin
                // first batch
                #60;
                sram_read_to_dram_in = 1;
                sram_read_to_dram_first_in = 1;
                sram_dequeue_dram_port_in = 1;
                sram_dequeue_dram_start_buffer_in = 3;
                sram_dequeue_dram_in = 0;
                #10;
                sram_read_to_dram_in = 1;
                sram_read_to_dram_first_in = 0;
                sram_dequeue_dram_port_in = 1;
                sram_dequeue_dram_start_buffer_in = 3;
                sram_dequeue_dram_in = 0;
                #10;
                sram_read_to_dram_in = 1;
                sram_read_to_dram_first_in = 0;
                sram_dequeue_dram_port_in = 1;
                sram_dequeue_dram_start_buffer_in = 3;
                sram_dequeue_dram_in = 1;
                #10;
                sram_read_to_dram_in = 1;
                sram_read_to_dram_first_in = 1;
                sram_dequeue_dram_port_in = 1;
                sram_dequeue_dram_start_buffer_in = 6;
                sram_dequeue_dram_in = 0;
                #10;
                sram_read_to_dram_in = 1;
                sram_read_to_dram_first_in = 0;
                sram_dequeue_dram_port_in = 1;
                sram_dequeue_dram_start_buffer_in = 6;
                sram_dequeue_dram_in = 0;
                #10;
                sram_read_to_dram_in = 1;
                sram_read_to_dram_first_in = 0;
                sram_dequeue_dram_port_in = 1;
                sram_dequeue_dram_start_buffer_in = 6;
                sram_dequeue_dram_in = 1;
                // second batch
                #10;
                sram_read_to_dram_in = 1;
                sram_read_to_dram_first_in = 1;
                sram_dequeue_dram_port_in = 3;
                sram_dequeue_dram_start_buffer_in = 12;
                sram_dequeue_dram_in = 0;
                #10;
                sram_read_to_dram_in = 1;
                sram_read_to_dram_first_in = 0;
                sram_dequeue_dram_port_in = 3;
                sram_dequeue_dram_start_buffer_in = 12;
                sram_dequeue_dram_in = 0;
                #10;
                sram_read_to_dram_in = 1;
                sram_read_to_dram_first_in = 0;
                sram_dequeue_dram_port_in = 3;
                sram_dequeue_dram_start_buffer_in = 12;
                sram_dequeue_dram_in = 1;
                #10;
                sram_read_to_dram_in = 1;
                sram_read_to_dram_first_in = 1;
                sram_dequeue_dram_port_in = 3;
                sram_dequeue_dram_start_buffer_in = 15;
                sram_dequeue_dram_in = 0;
                #10;
                sram_read_to_dram_in = 1;
                sram_read_to_dram_first_in = 0;
                sram_dequeue_dram_port_in = 3;
                sram_dequeue_dram_start_buffer_in = 15;
                sram_dequeue_dram_in = 0;
                #10;
                sram_read_to_dram_in = 1;
                sram_read_to_dram_first_in = 0;
                sram_dequeue_dram_port_in = 3;
                sram_dequeue_dram_start_buffer_in = 15;
                sram_dequeue_dram_in = 1;
                #10;
                sram_read_to_dram_in = 0;

            end

            begin
                #180;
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