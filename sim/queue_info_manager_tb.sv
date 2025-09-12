`timescale 1ns / 1ps

module queue_info_manager_tb (

);

    parameter PORT_NUM = 4;
    parameter WBUFFER_ADDR_WIDTH = 8;
    parameter PREFETCH_ADDR_WIDTH = 10;
    parameter SRAM_READ_REQ_FIFO_DEPTH = 32;
    parameter DRAM_READ_REQ_FIFO_DEPTH = 256;
    parameter DRAM_VOQ_FIFO_DEPTH = 65536;

    // clock and reset
    reg clk;
    reg rst_n;
    // port tx credit update
    reg increase_port_tx_credit [0:PORT_NUM-1];
    reg [PREFETCH_ADDR_WIDTH:0] port_tx_credit_received [0:PORT_NUM-1];
    reg decrease_port_tx_credit [0:PORT_NUM-1];
    reg [PREFETCH_ADDR_WIDTH:0] port_tx_credit_consumed [0:PORT_NUM-1];
    // sram to dram credit update
    reg increase_sram_to_dram_credit;
    reg [WBUFFER_ADDR_WIDTH:0] sram_to_dram_credit_received;
    reg decrease_sram_to_dram_credit;
    reg [WBUFFER_ADDR_WIDTH:0] sram_to_dram_credit_consumed;
    // sram read to tx credit update
    reg increase_sram_read_to_tx_credit;
    reg [$clog2(SRAM_READ_REQ_FIFO_DEPTH):0] sram_read_to_tx_credit_received;
    reg decrease_sram_read_to_tx_credit;
    reg [$clog2(SRAM_READ_REQ_FIFO_DEPTH):0] sram_read_to_tx_credit_consumed;
    // sram read to dram credit update
    reg increase_sram_read_to_dram_credit;
    reg [$clog2(SRAM_READ_REQ_FIFO_DEPTH):0] sram_read_to_dram_credit_received;
    reg decrease_sram_read_to_dram_credit;
    reg [$clog2(SRAM_READ_REQ_FIFO_DEPTH):0] sram_read_to_dram_credit_consumed;
    // dram read to tx credit update
    reg increase_dram_read_to_tx_credit;
    reg [$clog2(DRAM_READ_REQ_FIFO_DEPTH):0] dram_read_to_tx_credit_received;
    reg decrease_dram_read_to_tx_credit;
    reg [$clog2(DRAM_READ_REQ_FIFO_DEPTH):0] dram_read_to_tx_credit_consumed;
    // dram voq
    reg increase_dram_voq_balance [0:PORT_NUM-1];
    reg [$clog2(DRAM_VOQ_FIFO_DEPTH):0] dram_voq_balance_received [0:PORT_NUM-1];
    reg decrease_dram_voq_balance [0:PORT_NUM-1];
    reg [$clog2(DRAM_VOQ_FIFO_DEPTH):0] dram_voq_balance_consumed [0:PORT_NUM-1];
    // credit output
    wire [PREFETCH_ADDR_WIDTH:0] port_tx_credit [0:PORT_NUM-1];
    wire [WBUFFER_ADDR_WIDTH:0] sram_to_dram_credit;
    wire [$clog2(SRAM_READ_REQ_FIFO_DEPTH):0] sram_read_to_tx_credit;
    wire [$clog2(SRAM_READ_REQ_FIFO_DEPTH):0] sram_read_to_dram_credit;
    wire [$clog2(DRAM_READ_REQ_FIFO_DEPTH):0] dram_read_to_tx_credit;
    wire [$clog2(DRAM_VOQ_FIFO_DEPTH):0] dram_voq_balance [0:PORT_NUM-1];
    // queue state switch
    reg sram_voq_enter_congest_state [0:PORT_NUM-1];
    reg sram_voq_remove_congest_state [0:PORT_NUM-1];
    wire [1:0] sram_voq_state [0:PORT_NUM-1];
    // start signal
    wire running;

    queue_info_manager #(
        .PORT_NUM(PORT_NUM),
        .WBUFFER_ADDR_WIDTH(WBUFFER_ADDR_WIDTH),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .SRAM_READ_REQ_FIFO_DEPTH(SRAM_READ_REQ_FIFO_DEPTH),
        .DRAM_READ_REQ_FIFO_DEPTH(DRAM_READ_REQ_FIFO_DEPTH),
        .DRAM_VOQ_FIFO_DEPTH(DRAM_VOQ_FIFO_DEPTH)
    ) queue_info_manager_i (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // port tx credit update
        .increase_port_tx_credit(increase_port_tx_credit),
        .port_tx_credit_received(port_tx_credit_received),
        .decrease_port_tx_credit(decrease_port_tx_credit),
        .port_tx_credit_consumed(port_tx_credit_consumed),
        // sram to dram credit update
        .increase_sram_to_dram_credit(increase_sram_to_dram_credit),
        .sram_to_dram_credit_received(sram_to_dram_credit_received),
        .decrease_sram_to_dram_credit(decrease_sram_to_dram_credit),
        .sram_to_dram_credit_consumed(sram_to_dram_credit_consumed),
        // sram read to tx credit upodate
        .increase_sram_read_to_tx_credit(increase_sram_read_to_tx_credit),
        .sram_read_to_tx_credit_received(sram_read_to_tx_credit_received),
        .decrease_sram_read_to_tx_credit(decrease_sram_read_to_tx_credit),
        .sram_read_to_tx_credit_consumed(sram_read_to_tx_credit_consumed),
        // sram read to dram credit update
        .increase_sram_read_to_dram_credit(increase_sram_read_to_dram_credit),
        .sram_read_to_dram_credit_received(sram_read_to_dram_credit_received),
        .decrease_sram_read_to_dram_credit(decrease_sram_read_to_dram_credit),
        .sram_read_to_dram_credit_consumed(sram_read_to_dram_credit_consumed),
        // dram read to tx credit update
        .increase_dram_read_to_tx_credit(increase_dram_read_to_tx_credit),
        .dram_read_to_tx_credit_received(dram_read_to_tx_credit_received),
        .decrease_dram_read_to_tx_credit(decrease_dram_read_to_tx_credit),
        .dram_read_to_tx_credit_consumed(dram_read_to_tx_credit_consumed),
        // dram voq
        .increase_dram_voq_balance(increase_dram_voq_balance),
        .dram_voq_balance_received(dram_voq_balance_received),
        .decrease_dram_voq_balance(decrease_dram_voq_balance),
        .dram_voq_balance_consumed(dram_voq_balance_consumed),
        // credit output
        .port_tx_credit(port_tx_credit),
        .sram_to_dram_credit(sram_to_dram_credit),
        .sram_read_to_tx_credit(sram_read_to_tx_credit),
        .sram_read_to_dram_credit(sram_read_to_dram_credit),
        .dram_read_to_tx_credit(dram_read_to_tx_credit),
        .dram_voq_balance(dram_voq_balance),
        // queue state switch
        .sram_voq_enter_congest_state(sram_voq_enter_congest_state),
        .sram_voq_remove_congest_state(sram_voq_remove_congest_state),
        .sram_voq_state(sram_voq_state),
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
        $dumpfile("queue_info_manager_tb.vcd");
        $dumpvars(0, queue_info_manager_tb);
    end

    integer i;
    initial begin
        rst_n = 0;
        for (i = 0; i < PORT_NUM; i++) begin
            increase_port_tx_credit[i] = 0;
            decrease_port_tx_credit[i] = 0;
            port_tx_credit_received[i] = 0;
            port_tx_credit_consumed[i] = 0;

            increase_dram_voq_balance[i] = 0;
            dram_voq_balance_received[i] = 0;
            decrease_dram_voq_balance[i] = 0;
            dram_voq_balance_consumed[i] = 0;

            sram_voq_enter_congest_state[i] = 0;
            sram_voq_remove_congest_state[i] = 0;
        end

        increase_sram_to_dram_credit = 0;
        sram_to_dram_credit_received = 0;
        decrease_sram_to_dram_credit = 0;
        sram_to_dram_credit_consumed = 0;

        increase_sram_read_to_tx_credit = 0;
        sram_read_to_tx_credit_received = 0;
        decrease_sram_read_to_tx_credit = 0;
        sram_read_to_tx_credit_consumed = 0;

        increase_sram_read_to_dram_credit = 0;
        sram_read_to_dram_credit_received = 0;
        decrease_sram_read_to_dram_credit = 0;
        sram_read_to_dram_credit_consumed = 0;

        increase_dram_read_to_tx_credit = 0;
        dram_read_to_tx_credit_received = 0;
        decrease_dram_read_to_tx_credit = 0;
        dram_read_to_tx_credit_consumed = 0;

        #11;
        rst_n = 1;

        #20;
        fork
            // port tx credit
            begin
                increase_port_tx_credit[0] = 1;
                port_tx_credit_received[0] = 3;
                #10;
                increase_port_tx_credit[0] = 0;
                decrease_port_tx_credit[0] = 1;
                port_tx_credit_consumed[0] = 3;
                #10;
                increase_port_tx_credit[0] = 1;
                decrease_port_tx_credit[0] = 1;
                port_tx_credit_received[0] = 6;
                port_tx_credit_consumed[0] = 3;
                #10;
                increase_port_tx_credit[0] = 1;
                decrease_port_tx_credit[0] = 1;
                port_tx_credit_received[0] = 3;
                port_tx_credit_consumed[0] = 6;
                #10;
                increase_port_tx_credit[0] = 0;
                decrease_port_tx_credit[0] = 0;
            end

            // port tx credit
            begin
                #10;
                increase_port_tx_credit[2] = 1;
                port_tx_credit_received[2] = 4;
                #10;
                increase_port_tx_credit[2] = 0;
                decrease_port_tx_credit[2] = 1;
                port_tx_credit_consumed[2] = 4;
                #10;
                increase_port_tx_credit[2] = 1;
                decrease_port_tx_credit[2] = 1;
                port_tx_credit_received[2] = 8;
                port_tx_credit_consumed[2] = 4;
                #10;
                increase_port_tx_credit[2] = 1;
                decrease_port_tx_credit[2] = 1;
                port_tx_credit_received[2] = 4;
                port_tx_credit_consumed[2] = 8;
                #10;
                increase_port_tx_credit[2] = 0;
                decrease_port_tx_credit[2] = 0;
            end

            // sram to dram credit
            begin
                increase_sram_to_dram_credit = 1;
                sram_to_dram_credit_received = 5;
                #10;
                increase_sram_to_dram_credit = 0;
                decrease_sram_to_dram_credit = 1;
                sram_to_dram_credit_consumed = 5;
                #10;
                increase_sram_to_dram_credit = 1;
                decrease_sram_to_dram_credit = 1;
                sram_to_dram_credit_received = 10;
                sram_to_dram_credit_consumed = 5;
                #10;
                increase_sram_to_dram_credit = 1;
                decrease_sram_to_dram_credit = 1;
                sram_to_dram_credit_received = 5;
                sram_to_dram_credit_consumed = 10;
                #10;
                increase_sram_to_dram_credit = 0;
                decrease_sram_to_dram_credit = 0;
            end

            // sram read to tx credit
            begin
                increase_sram_read_to_tx_credit = 1;
                sram_read_to_tx_credit_received = 6;
                #10;
                increase_sram_read_to_tx_credit = 0;
                decrease_sram_read_to_tx_credit = 1;
                sram_read_to_tx_credit_consumed = 6;
                #10;
                increase_sram_read_to_tx_credit = 1;
                decrease_sram_read_to_tx_credit = 1;
                sram_read_to_tx_credit_received = 12;
                sram_read_to_tx_credit_consumed = 6;
                #10;
                increase_sram_read_to_tx_credit = 1;
                decrease_sram_read_to_tx_credit = 1;
                sram_read_to_tx_credit_received = 6;
                sram_read_to_tx_credit_consumed = 12;
                #10;
                increase_sram_read_to_tx_credit = 0;
                decrease_sram_read_to_tx_credit = 0;
            end

            // sram read to dram credit
            begin
                increase_sram_read_to_dram_credit = 1;
                sram_read_to_dram_credit_received = 7;
                #10;
                increase_sram_read_to_dram_credit = 0;
                decrease_sram_read_to_dram_credit = 1;
                sram_read_to_dram_credit_consumed = 7;
                #10;
                increase_sram_read_to_dram_credit = 1;
                decrease_sram_read_to_dram_credit = 1;
                sram_read_to_dram_credit_received = 14;
                sram_read_to_dram_credit_consumed = 7;
                #10;
                increase_sram_read_to_dram_credit = 1;
                decrease_sram_read_to_dram_credit = 1;
                sram_read_to_dram_credit_received = 7;
                sram_read_to_dram_credit_consumed = 14;
                #10;
                increase_sram_read_to_dram_credit = 0;
                decrease_sram_read_to_dram_credit = 0;
            end

            // dram read to tx credit
            begin
                increase_dram_read_to_tx_credit = 1;
                dram_read_to_tx_credit_received = 8;
                #10;
                increase_dram_read_to_tx_credit = 0;
                decrease_dram_read_to_tx_credit = 1;
                dram_read_to_tx_credit_consumed = 8;
                #10;
                increase_dram_read_to_tx_credit = 1;
                decrease_dram_read_to_tx_credit = 1;
                dram_read_to_tx_credit_received = 16;
                dram_read_to_tx_credit_consumed = 8;
                #10;
                increase_dram_read_to_tx_credit = 1;
                decrease_dram_read_to_tx_credit = 1;
                dram_read_to_tx_credit_received = 8;
                dram_read_to_tx_credit_consumed = 16;
                #10;
                increase_dram_read_to_tx_credit = 0;
                decrease_dram_read_to_tx_credit = 0;
            end

            // dram voq
            begin
                increase_dram_voq_balance[1] = 1;
                dram_voq_balance_received[1] = 9;
                #10;
                increase_dram_voq_balance[1] = 0;
                decrease_dram_voq_balance[1] = 1;
                dram_voq_balance_consumed[1] = 9;
                #10;
                increase_dram_voq_balance[1] = 1;
                decrease_dram_voq_balance[1] = 1;
                dram_voq_balance_received[1] = 18;
                dram_voq_balance_consumed[1] = 9;
                #10;
                increase_dram_voq_balance[1] = 1;
                decrease_dram_voq_balance[1] = 1;
                dram_voq_balance_received[1] = 9;
                dram_voq_balance_consumed[1] = 18;
                #10;
                increase_dram_voq_balance[1] = 0;
                decrease_dram_voq_balance[1] = 0;
            end

            // dram voq
            begin
                increase_dram_voq_balance[3] = 1;
                dram_voq_balance_received[3] = 10;
                #10;
                increase_dram_voq_balance[3] = 0;
                decrease_dram_voq_balance[3] = 1;
                dram_voq_balance_consumed[3] = 10;
                #10;
                increase_dram_voq_balance[3] = 1;
                decrease_dram_voq_balance[3] = 1;
                dram_voq_balance_received[3] = 20;
                dram_voq_balance_consumed[3] = 10;
                #10;
                increase_dram_voq_balance[3] = 1;
                decrease_dram_voq_balance[3] = 1;
                dram_voq_balance_received[3] = 10;
                dram_voq_balance_consumed[3] = 20;
                #10;
                increase_dram_voq_balance[3] = 0;
                decrease_dram_voq_balance[3] = 0;
            end

            begin
                #100;
                increase_dram_voq_balance[0] = 1;
                dram_voq_balance_received[0] = 10;
                #100;
                increase_dram_voq_balance[0] = 1;
                dram_voq_balance_received[0] = 10;
                #100;
                increase_dram_voq_balance[0] = 0;
                decrease_dram_voq_balance[0] = 1;
                dram_voq_balance_consumed[0] = 200;
                #10;
                decrease_dram_voq_balance[0] = 0;
            end

            // queue state switch
            begin
                #30;
                sram_voq_enter_congest_state[0] = 1;
                #100;
                sram_voq_remove_congest_state[0] = 1;
                sram_voq_enter_congest_state[0] = 0;
                #100;
                sram_voq_enter_congest_state[0] = 1;
                sram_voq_remove_congest_state[0] = 0;
                #50;
                sram_voq_remove_congest_state[0] = 1;
                sram_voq_enter_congest_state[0] = 0;
            end

        join
    end

endmodule