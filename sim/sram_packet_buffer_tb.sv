`timescale 1ns / 1ps

module sram_packet_buffer_tb (

);
    
    parameter CELL_DATA_WIDTH = 256;
    parameter SRAM_ADDR_WIDTH = 4;
    parameter CELL_NUM_WIDTH = 5;
    parameter PORT_NUM = 4;
    parameter PORT_WIDTH = 4;
    parameter SRAM_READ_REQ_FIFO_DEPTH = 16;
    parameter PREFETCH_ADDR_WIDTH = 10;
    parameter CELL_ID_WIDTH = 64;
    parameter PACKED_CELL_NUM = 6;
    localparam READ_META_WIDTH = PREFETCH_ADDR_WIDTH + CELL_ID_WIDTH;

    // clock and reset
    reg clk;
    reg rst_n;
    // pkt in
    reg [CELL_DATA_WIDTH-1:0] cell_in;
    reg cell_valid_in;
    wire cell_rd;
    reg [PORT_WIDTH-1:0] port_in;
    reg [CELL_NUM_WIDTH-1:0] cell_num_in;
    reg pkt_valid;
    wire next_pkt;
    // pkt decision
    wire pkt_drop;
    // congestion manager
    reg [SRAM_ADDR_WIDTH:0] free_sram_cells;
    reg [SRAM_ADDR_WIDTH:0] sram_voq_len [0:PORT_NUM-1];
    wire sram_write_en;
    wire sram_read_en;
    // sram enqueue
    wire sram_enqueue;
    wire [PORT_WIDTH-1:0] sram_enqueue_port;
    wire [CELL_NUM_WIDTH-1:0] sram_enqueue_cell_num;
    wire [SRAM_ADDR_WIDTH-1:0] sram_enqueue_start_buffer;
    // sram dequeue
    reg sram_read_to_tx_in;
    reg [PORT_NUM-1:0] sram_dequeue_tx_port_in;
    reg [CELL_NUM_WIDTH-1:0] sram_dequeue_tx_cell_num_in;
    reg [SRAM_ADDR_WIDTH-1:0] sram_dequeue_tx_start_buffer_in;
    reg [PREFETCH_ADDR_WIDTH-1:0] sram_dequeue_tx_prefetch_buffer_in;
    reg [CELL_ID_WIDTH-1:0] sram_dequeue_tx_cell_id_in;
    reg sram_read_to_tx_first_in;
    reg sram_dequeue_tx_in;
    reg sram_read_to_dram_in;
    reg [PORT_NUM-1:0] sram_dequeue_dram_port_in;
    reg [CELL_NUM_WIDTH-1:0] sram_dequeue_dram_cell_num_in;
    reg [SRAM_ADDR_WIDTH-1:0] sram_dequeue_dram_start_buffer_in;
    reg sram_read_to_dram_first_in;
    reg sram_dequeue_dram_in;
    wire sram_dequeue_out;
    wire [CELL_NUM_WIDTH-1:0] sram_dequeue_cell_num_out;
    wire [PORT_WIDTH-1:0] sram_dequeue_port_out;
    // sram read data
    wire sram_read_to_tx_out;
    wire sram_read_to_dram_out;
    wire [CELL_DATA_WIDTH-1:0] sram_read_data_out;
    wire [PORT_WIDTH-1:0] sram_read_port_out;
    wire [READ_META_WIDTH-1:0] sram_read_meta_out;
    reg sram_read_to_tx_rd_out;
    reg sram_read_to_dram_rd_out;
    // credits
    wire increase_sram_read_to_dram_credit;
    wire increase_sram_read_to_tx_credit;
    // start signal
    wire running;
    // debug
    wire [SRAM_ADDR_WIDTH-1:0] d_sram_write_addr;

    sram_packet_buffer #(
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .SRAM_ADDR_WIDTH(SRAM_ADDR_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .PORT_NUM(PORT_NUM),
        .PORT_WIDTH(PORT_WIDTH),
        .SRAM_READ_REQ_FIFO_DEPTH(SRAM_READ_REQ_FIFO_DEPTH),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .CELL_ID_WIDTH(CELL_ID_WIDTH),
        .PACKED_CELL_NUM(PACKED_CELL_NUM)
    ) UUT (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // pkt in 
        .cell_in(cell_in),
        .cell_valid_in(cell_valid_in),
        .cell_rd(cell_rd),
        .port_in(port_in),
        .cell_num_in(cell_num_in),
        .pkt_valid(pkt_valid),
        .next_pkt(next_pkt),
        // pkt decision
        .pkt_drop(pkt_drop),
        // congestion manager
        .free_sram_cells(free_sram_cells),
        .sram_voq_len(sram_voq_len),
        .sram_write_en(sram_write_en),
        .sram_read_en(sram_read_en),
        // sram enqueue
        .sram_enqueue(sram_enqueue),
        .sram_enqueue_port(sram_enqueue_port),
        .sram_enqueue_cell_num(sram_enqueue_cell_num),
        .sram_enqueue_start_buffer(sram_enqueue_start_buffer),
        // sram dequeue
        .sram_read_to_tx_in(sram_read_to_tx_in),
        .sram_dequeue_tx_port_in(sram_dequeue_tx_port_in),
        .sram_dequeue_tx_cell_num_in(sram_dequeue_tx_cell_num_in),
        .sram_dequeue_tx_start_buffer_in(sram_dequeue_tx_start_buffer_in),
        .sram_dequeue_tx_prefetch_buffer_in(sram_dequeue_tx_prefetch_buffer_in),
        .sram_dequeue_tx_cell_id_in(sram_dequeue_tx_cell_id_in),
        .sram_read_to_tx_first_in(sram_read_to_tx_first_in),
        .sram_dequeue_tx_in(sram_dequeue_tx_in),
        .sram_read_to_dram_in(sram_read_to_dram_in),
        .sram_dequeue_dram_port_in(sram_dequeue_dram_port_in),
        .sram_dequeue_dram_cell_num_in(sram_dequeue_dram_cell_num_in),
        .sram_dequeue_dram_start_buffer_in(sram_dequeue_dram_start_buffer_in),
        .sram_read_to_dram_first_in(sram_read_to_dram_first_in),
        .sram_dequeue_dram_in(sram_dequeue_dram_in),
        .sram_dequeue_out(sram_dequeue_out),
        .sram_dequeue_cell_num_out(sram_dequeue_cell_num_out),
        .sram_dequeue_port_out(sram_dequeue_port_out),
        // sram read data
        .sram_read_to_tx_out(sram_read_to_tx_out),
        .sram_read_to_dram_out(sram_read_to_dram_out),
        .sram_read_data_out(sram_read_data_out),
        .sram_read_port_out(sram_read_port_out),
        .sram_read_meta_out(sram_read_meta_out),
        .sram_read_to_tx_rd_out(sram_read_to_tx_rd_out),
        .sram_read_to_dram_rd_out(sram_read_to_dram_rd_out),
        // credits
        .increase_sram_read_to_tx_credit(increase_sram_read_to_tx_credit),
        .increase_sram_read_to_dram_credit(increase_sram_read_to_dram_credit),
        // start signal
        .running(running),
        // debug
        .d_sram_write_addr(d_sram_write_addr)
    );

    always begin
        clk = 1;
        #5;
        clk = 0;
        #5;
    end

    initial begin
        $dumpfile("sram_packet_buffer_tb.vcd");
        $dumpvars(0, sram_packet_buffer_tb);
    end

    integer i;
    initial begin
        rst_n = 0;
        cell_valid_in = 0;
        pkt_valid = 0;
        free_sram_cells = 16;
        for (i = 0; i < PORT_NUM; i++) begin
            sram_voq_len[i] = 0;
        end
        sram_read_to_tx_in = 0;
        sram_read_to_dram_in = 0;
        sram_read_to_tx_rd_out = 1;
        sram_read_to_dram_rd_out = 1;
        cell_in = {CELL_DATA_WIDTH/2{2'b01}};

        #11;
        rst_n = 1;

        #200;
        fork
            // sram enqueue
            begin
                pkt_valid = 1;
                cell_valid_in = 1;
                cell_num_in = 3;
                port_in = 0;
                #10;
                port_in = 1;
                #30;
                port_in = 2;
                #30;
                port_in = 3;
                #30;
                repeat (2) begin
                    port_in = 1;
                    #30;
                    port_in = 1;
                    #30;
                    port_in = 1;
                    #30;
                    port_in = 0;
                    #30;
                end
                pkt_valid = 0;
            end

            // free sram slots
            begin
                #20;
                repeat (10) begin
                    free_sram_cells -= 1;
                    #10;
                end

                #180;
                repeat (3) begin
                    free_sram_cells -= 1;
                    #10;
                end

                #50;
                
                repeat (16) begin
                    free_sram_cells += 1;
                    #10;
                end
            end

            // queue len
            begin
                #40;
                sram_voq_len[0] += 3;
                #100;
                sram_voq_len[0] -= 3;
                
            end

            begin
                #70;
                sram_voq_len[1] += 3;
                #100;
                sram_voq_len[1] -= 3;

                #20;
                sram_voq_len[1] += 3;
                #30;
                sram_voq_len[1] += 3;
                #30;
                sram_voq_len[1] += 3;
                #40;
                sram_voq_len[1] -= 3;
                #30;
                sram_voq_len[1] -= 3;
                #30;
                sram_voq_len[1] -= 3;
            end

            begin
                #100;
                sram_voq_len[2] += 3;
                #100;
                sram_voq_len[2] -= 3;
            end

            begin
                #130;
                sram_voq_len[3] += 3;
                #100;
                sram_voq_len[3] -= 3;
            end

            // sram dequeue tx
            begin
                // pd 1
                #80;
                sram_read_to_tx_in = 1;
                sram_dequeue_tx_port_in = 0;
                sram_dequeue_tx_cell_num_in = 3;
                sram_dequeue_tx_start_buffer_in = 0;
                sram_dequeue_tx_prefetch_buffer_in = 0;
                sram_dequeue_tx_cell_id_in = 0;
                sram_read_to_tx_first_in = 1;
                sram_dequeue_tx_in = 0;
                #10;
                sram_read_to_tx_in = 1;
                sram_dequeue_tx_port_in = 0;
                sram_dequeue_tx_cell_num_in = 3;
                sram_dequeue_tx_start_buffer_in = 0;
                sram_dequeue_tx_prefetch_buffer_in = 1;
                sram_dequeue_tx_cell_id_in = 1;
                sram_read_to_tx_first_in = 0;
                sram_dequeue_tx_in = 0;
                #10;
                sram_read_to_tx_in = 1;
                sram_dequeue_tx_port_in = 0;
                sram_dequeue_tx_cell_num_in = 3;
                sram_dequeue_tx_start_buffer_in = 0;
                sram_dequeue_tx_prefetch_buffer_in = 2;
                sram_dequeue_tx_cell_id_in = 2;
                sram_read_to_tx_first_in = 0;
                sram_dequeue_tx_in = 1;
                // pd 2
                #10;
                sram_read_to_tx_in = 1;
                sram_dequeue_tx_port_in = 1;
                sram_dequeue_tx_cell_num_in = 3;
                sram_dequeue_tx_start_buffer_in = 3;
                sram_dequeue_tx_prefetch_buffer_in = 3;
                sram_dequeue_tx_cell_id_in = 3;
                sram_read_to_tx_first_in = 1;
                sram_dequeue_tx_in = 0;
                #10;
                sram_read_to_tx_in = 1;
                sram_dequeue_tx_port_in = 1;
                sram_dequeue_tx_cell_num_in = 3;
                sram_dequeue_tx_start_buffer_in = 3;
                sram_dequeue_tx_prefetch_buffer_in = 4;
                sram_dequeue_tx_cell_id_in = 4;
                sram_read_to_tx_first_in = 0;
                sram_dequeue_tx_in = 0;
                #10;
                sram_read_to_tx_in = 1;
                sram_dequeue_tx_port_in = 1;
                sram_dequeue_tx_cell_num_in = 3;
                sram_dequeue_tx_start_buffer_in = 3;
                sram_dequeue_tx_prefetch_buffer_in = 5;
                sram_dequeue_tx_cell_id_in = 5;
                sram_read_to_tx_first_in = 0;
                sram_dequeue_tx_in = 1;
                // pd 3
                #10;
                sram_read_to_tx_in = 1;
                sram_dequeue_tx_port_in = 2;
                sram_dequeue_tx_cell_num_in = 3;
                sram_dequeue_tx_start_buffer_in = 6;
                sram_dequeue_tx_prefetch_buffer_in = 6;
                sram_dequeue_tx_cell_id_in = 6;
                sram_read_to_tx_first_in = 1;
                sram_dequeue_tx_in = 0;
                #10;
                sram_read_to_tx_in = 1;
                sram_dequeue_tx_port_in = 2;
                sram_dequeue_tx_cell_num_in = 3;
                sram_dequeue_tx_start_buffer_in = 6;
                sram_dequeue_tx_prefetch_buffer_in = 7;
                sram_dequeue_tx_cell_id_in = 7;
                sram_read_to_tx_first_in = 0;
                sram_dequeue_tx_in = 0;
                #10;
                sram_read_to_tx_in = 1;
                sram_dequeue_tx_port_in = 2;
                sram_dequeue_tx_cell_num_in = 3;
                sram_dequeue_tx_start_buffer_in = 6;
                sram_dequeue_tx_prefetch_buffer_in = 8;
                sram_dequeue_tx_cell_id_in = 8;
                sram_read_to_tx_first_in = 0;
                sram_dequeue_tx_in = 1;
                // pd 4
                #10;
                sram_read_to_tx_in = 1;
                sram_dequeue_tx_port_in = 3;
                sram_dequeue_tx_cell_num_in = 3;
                sram_dequeue_tx_start_buffer_in = 9;
                sram_dequeue_tx_prefetch_buffer_in = 9;
                sram_dequeue_tx_cell_id_in = 9;
                sram_read_to_tx_first_in = 1;
                sram_dequeue_tx_in = 0;
                #10;
                sram_read_to_tx_in = 1;
                sram_dequeue_tx_port_in = 3;
                sram_dequeue_tx_cell_num_in = 3;
                sram_dequeue_tx_start_buffer_in = 9;
                sram_dequeue_tx_prefetch_buffer_in = 10;
                sram_dequeue_tx_cell_id_in = 10;
                sram_read_to_tx_first_in = 0;
                sram_dequeue_tx_in = 0;
                #10;
                sram_read_to_tx_in = 1;
                sram_dequeue_tx_port_in = 3;
                sram_dequeue_tx_cell_num_in = 3;
                sram_dequeue_tx_start_buffer_in = 9;
                sram_dequeue_tx_prefetch_buffer_in = 11;
                sram_dequeue_tx_cell_id_in = 11;
                sram_read_to_tx_first_in = 0;
                sram_dequeue_tx_in = 1;
                // pd 5
                #10;
                sram_read_to_tx_in = 1;
                sram_dequeue_tx_port_in = 1;
                sram_dequeue_tx_cell_num_in = 3;
                sram_dequeue_tx_start_buffer_in = 12;
                sram_dequeue_tx_prefetch_buffer_in = 12;
                sram_dequeue_tx_cell_id_in = 12;
                sram_read_to_tx_first_in = 1;
                sram_dequeue_tx_in = 0;
                #10;
                sram_read_to_tx_in = 1;
                sram_dequeue_tx_port_in = 1;
                sram_dequeue_tx_cell_num_in = 3;
                sram_dequeue_tx_start_buffer_in = 12;
                sram_dequeue_tx_prefetch_buffer_in = 13;
                sram_dequeue_tx_cell_id_in = 13;
                sram_read_to_tx_first_in = 0;
                sram_dequeue_tx_in = 0;
                #10;
                sram_read_to_tx_in = 1;
                sram_dequeue_tx_port_in = 1;
                sram_dequeue_tx_cell_num_in = 3;
                sram_dequeue_tx_start_buffer_in = 12;
                sram_dequeue_tx_prefetch_buffer_in = 14;
                sram_dequeue_tx_cell_id_in = 14;
                sram_read_to_tx_first_in = 0;
                sram_dequeue_tx_in = 1;
                // pd 6
                #10
                sram_read_to_tx_in = 1;
                sram_dequeue_tx_port_in = 1;
                sram_dequeue_tx_cell_num_in = 3;
                sram_dequeue_tx_start_buffer_in = 15;
                sram_dequeue_tx_prefetch_buffer_in = 15;
                sram_dequeue_tx_cell_id_in = 15;
                sram_read_to_tx_first_in = 1;
                sram_dequeue_tx_in = 0;
                #10
                sram_read_to_tx_in = 1;
                sram_dequeue_tx_port_in = 1;
                sram_dequeue_tx_cell_num_in = 3;
                sram_dequeue_tx_start_buffer_in = 15;
                sram_dequeue_tx_prefetch_buffer_in = 16;
                sram_dequeue_tx_cell_id_in = 16;
                sram_read_to_tx_first_in = 0;
                sram_dequeue_tx_in = 0;
                #10;
                sram_read_to_tx_in = 1;
                sram_dequeue_tx_port_in = 1;
                sram_dequeue_tx_cell_num_in = 3;
                sram_dequeue_tx_start_buffer_in = 15;
                sram_dequeue_tx_prefetch_buffer_in = 17;
                sram_dequeue_tx_cell_id_in = 17;
                sram_read_to_tx_first_in = 0;
                sram_dequeue_tx_in = 1;
                #10;
                sram_read_to_tx_in = 0;
                // pd 7
                #30
                sram_read_to_tx_in = 1;
                sram_dequeue_tx_port_in = 0;
                sram_dequeue_tx_cell_num_in = 3;
                sram_dequeue_tx_start_buffer_in = 5;
                sram_dequeue_tx_prefetch_buffer_in = 18;
                sram_dequeue_tx_cell_id_in = 18;
                sram_read_to_tx_first_in = 1;
                sram_dequeue_tx_in = 0;
                #10
                sram_read_to_tx_in = 1;
                sram_dequeue_tx_port_in = 0;
                sram_dequeue_tx_cell_num_in = 3;
                sram_dequeue_tx_start_buffer_in = 5;
                sram_dequeue_tx_prefetch_buffer_in = 19;
                sram_dequeue_tx_cell_id_in = 19;
                sram_read_to_tx_first_in = 0;
                sram_dequeue_tx_in = 0;
                #10
                sram_read_to_tx_in = 1;
                sram_dequeue_tx_port_in = 0;
                sram_dequeue_tx_cell_num_in = 3;
                sram_dequeue_tx_start_buffer_in = 5;
                sram_dequeue_tx_prefetch_buffer_in = 20;
                sram_dequeue_tx_cell_id_in = 20;
                sram_read_to_tx_first_in = 0;
                sram_dequeue_tx_in = 1;
                #10;
                sram_read_to_tx_in = 0;
                // pd 8
                #60;
                sram_read_to_tx_in = 1;
                sram_dequeue_tx_port_in = 0;
                sram_dequeue_tx_cell_num_in = 3;
                sram_dequeue_tx_start_buffer_in = 1;
                sram_dequeue_tx_prefetch_buffer_in = 21;
                sram_dequeue_tx_cell_id_in = 21;
                sram_read_to_tx_first_in = 1;
                sram_dequeue_tx_in = 0;
                #10
                sram_read_to_tx_in = 1;
                sram_dequeue_tx_port_in = 0;
                sram_dequeue_tx_cell_num_in = 3;
                sram_dequeue_tx_start_buffer_in = 1;
                sram_dequeue_tx_prefetch_buffer_in = 22;
                sram_dequeue_tx_cell_id_in = 22;
                sram_read_to_tx_first_in = 0;
                sram_dequeue_tx_in = 0;
                #10;
                sram_read_to_tx_in = 1;
                sram_dequeue_tx_port_in = 0;
                sram_dequeue_tx_cell_num_in = 3;
                sram_dequeue_tx_start_buffer_in = 1;
                sram_dequeue_tx_prefetch_buffer_in = 23;
                sram_dequeue_tx_cell_id_in = 23;
                sram_read_to_tx_first_in = 0;
                sram_dequeue_tx_in = 1;
                #10;
                sram_read_to_tx_in = 0;
            end

            // sram dequeue dram
            begin
                // pd 1
                #290;
                sram_read_to_dram_in = 1;
                sram_dequeue_dram_port_in = 1;
                sram_dequeue_dram_cell_num_in = 3;
                sram_dequeue_dram_start_buffer_in = 2;
                sram_read_to_dram_first_in = 1;
                sram_dequeue_dram_in = 0;
                #10;
                sram_read_to_dram_in = 1;
                sram_dequeue_dram_port_in = 1;
                sram_dequeue_dram_cell_num_in = 3;
                sram_dequeue_dram_start_buffer_in = 2;
                sram_read_to_dram_first_in = 0;
                sram_dequeue_dram_in = 0;
                #10;
                sram_read_to_dram_in = 1;
                sram_dequeue_dram_port_in = 1;
                sram_dequeue_dram_cell_num_in = 3;
                sram_dequeue_dram_start_buffer_in = 2;
                sram_read_to_dram_first_in = 0;
                sram_dequeue_dram_in = 1;
                // pd 2
                #10;
                sram_read_to_dram_in = 1;
                sram_dequeue_dram_port_in = 1;
                sram_dequeue_dram_cell_num_in = 3;
                sram_dequeue_dram_start_buffer_in = 8;
                sram_read_to_dram_first_in = 1;
                sram_dequeue_dram_in = 0;
                #10;
                sram_read_to_dram_in = 1;
                sram_dequeue_dram_port_in = 1;
                sram_dequeue_dram_cell_num_in = 3;
                sram_dequeue_dram_start_buffer_in = 8;
                sram_read_to_dram_first_in = 0;
                sram_dequeue_dram_in = 0;
                #10;
                sram_read_to_dram_in = 1;
                sram_dequeue_dram_port_in = 1;
                sram_dequeue_dram_cell_num_in = 3;
                sram_dequeue_dram_start_buffer_in = 8;
                sram_read_to_dram_first_in = 0;
                sram_dequeue_dram_in = 1;
                // pd 3
                #10;
                sram_read_to_dram_in = 1;
                sram_dequeue_dram_port_in = 1;
                sram_dequeue_dram_cell_num_in = 3;
                sram_dequeue_dram_start_buffer_in = 11;
                sram_read_to_dram_first_in = 1;
                sram_dequeue_dram_in = 0;
                #10;
                sram_read_to_dram_in = 1;
                sram_dequeue_dram_port_in = 1;
                sram_dequeue_dram_cell_num_in = 3;
                sram_dequeue_dram_start_buffer_in = 11;
                sram_read_to_dram_first_in = 0;
                sram_dequeue_dram_in = 0;
                #10;
                sram_read_to_dram_in = 1;
                sram_dequeue_dram_port_in = 1;
                sram_dequeue_dram_cell_num_in = 3;
                sram_dequeue_dram_start_buffer_in = 11;
                sram_read_to_dram_first_in = 0;
                sram_dequeue_dram_in = 1;
                // pd 4
                #10;
                sram_read_to_dram_in = 1;
                sram_dequeue_dram_port_in = 1;
                sram_dequeue_dram_cell_num_in = 3;
                sram_dequeue_dram_start_buffer_in = 14;
                sram_read_to_dram_first_in = 1;
                sram_dequeue_dram_in = 0;
                #10;
                sram_read_to_dram_in = 1;
                sram_dequeue_dram_port_in = 1;
                sram_dequeue_dram_cell_num_in = 3;
                sram_dequeue_dram_start_buffer_in = 14;
                sram_read_to_dram_first_in = 0;
                sram_dequeue_dram_in = 0;
                #10;
                sram_read_to_dram_in = 1;
                sram_dequeue_dram_port_in = 1;
                sram_dequeue_dram_cell_num_in = 3;
                sram_dequeue_dram_start_buffer_in = 14;
                sram_read_to_dram_first_in = 0;
                sram_dequeue_dram_in = 1;
                #10;
                sram_read_to_dram_in = 0;
            end

            begin
                #440;
                repeat (2) begin
                    sram_read_to_tx_rd_out = 0;
                    #10;
                    sram_read_to_tx_rd_out = 1;
                    #10;
                end
            end

            begin
                #490;
                repeat (5) begin
                    sram_read_to_dram_rd_out = 0;
                    #10;
                    sram_read_to_dram_rd_out = 1;
                    #10;
                end
            end
        join
    end

endmodule