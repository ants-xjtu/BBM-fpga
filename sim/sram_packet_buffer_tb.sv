`timescale 1ns / 1ps

module sram_packet_buffer_tb (

);
    
    parameter CELL_DATA_WIDTH = 8;
    parameter SRAM_ADDR_WIDTH = 4;
    parameter CELL_NUM_WIDTH = 5;
    parameter PORT_NUM = 4;
    parameter PORT_WIDTH = 4;
    parameter SRAM_READ_REQ_FIFO_DEPTH = 8;
    parameter PREFETCH_ADDR_WIDTH = 8;
    parameter CELL_ID_WIDTH = 8;
    parameter PACKED_CELL_NUM = 6;
    parameter WBUFFER_ADDR_WIDTH = 3;
    parameter READ_DATA_FIFO_DEPTH = 8;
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
    wire admission_grant_map [0:PORT_NUM-1];
    // sram write req
    wire sram_write_en;
    wire [SRAM_ADDR_WIDTH-1:0] sram_write_addr;
    wire [CELL_DATA_WIDTH-1:0] sram_write_data;
    // sram enqueue
    wire sram_enqueue;
    wire [PORT_WIDTH-1:0] sram_enqueue_port;
    wire [CELL_NUM_WIDTH-1:0] sram_enqueue_cell_num;
    wire [SRAM_ADDR_WIDTH-1:0] sram_enqueue_start_buffer;
    // sram dequeue to port
    reg sram_read_to_tx_in;
    reg [PORT_NUM-1:0] sram_dequeue_tx_port_in;
    reg [SRAM_ADDR_WIDTH-1:0] sram_dequeue_tx_start_buffer_in;
    reg [PREFETCH_ADDR_WIDTH-1:0] sram_dequeue_tx_prefetch_buffer_in;
    reg [CELL_ID_WIDTH-1:0] sram_dequeue_tx_cell_id_in;
    reg sram_read_to_tx_first_in;
    reg sram_dequeue_tx_in;
    // sram dequeue to dram
    reg sram_read_to_dram_in;
    reg [PORT_NUM-1:0] sram_dequeue_dram_port_in;
    reg [SRAM_ADDR_WIDTH-1:0] sram_dequeue_dram_start_buffer_in;
    reg sram_read_to_dram_first_in;
    reg sram_dequeue_dram_in;
    wire sram_read_to_dram_rd_in;
    // sram read req
    wire sram_read_en;
    wire [SRAM_ADDR_WIDTH-1:0] sram_read_addr;
    // sram dequeue
    wire sram_dequeue_out;
    wire [PORT_WIDTH-1:0] sram_dequeue_port_out;
    wire sram_dequeue_to_dram_out;
    // sram read data in
    reg sram_read_data_valid_in;
    reg [CELL_DATA_WIDTH-1:0] sram_read_data_in;
    // sram read data out
    wire sram_read_to_tx_out;
    wire sram_read_to_dram_out;
    wire [CELL_DATA_WIDTH-1:0] sram_read_data_out;
    wire [PORT_WIDTH-1:0] sram_read_port_out;
    wire [READ_META_WIDTH-1:0] sram_read_meta_out;
    // credits
    reg increase_wbuffer_credit;
    reg increase_cell_tx_fifo_credit;
    // stat
    wire [WBUFFER_ADDR_WIDTH:0] wbuffer_usage;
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
        .PACKED_CELL_NUM(PACKED_CELL_NUM),
        .WBUFFER_ADDR_WIDTH(WBUFFER_ADDR_WIDTH),
        .READ_DATA_FIFO_DEPTH(READ_DATA_FIFO_DEPTH)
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
        .admission_grant_map(admission_grant_map),
        // sram write req
        .sram_write_en(sram_write_en),
        .sram_write_addr(sram_write_addr),
        .sram_write_data(sram_write_data),
        // sram enqueue
        .sram_enqueue(sram_enqueue),
        .sram_enqueue_port(sram_enqueue_port),
        .sram_enqueue_cell_num(sram_enqueue_cell_num),
        .sram_enqueue_start_buffer(sram_enqueue_start_buffer),
        // sram dequeue to port
        .sram_read_to_tx_in(sram_read_to_tx_in),
        .sram_dequeue_tx_port_in(sram_dequeue_tx_port_in),
        .sram_dequeue_tx_start_buffer_in(sram_dequeue_tx_start_buffer_in),
        .sram_dequeue_tx_prefetch_buffer_in(sram_dequeue_tx_prefetch_buffer_in),
        .sram_dequeue_tx_cell_id_in(sram_dequeue_tx_cell_id_in),
        .sram_read_to_tx_first_in(sram_read_to_tx_first_in),
        .sram_dequeue_tx_in(sram_dequeue_tx_in),
        // sram dequeue to dram
        .sram_read_to_dram_in(sram_read_to_dram_in),
        .sram_dequeue_dram_port_in(sram_dequeue_dram_port_in),
        .sram_dequeue_dram_start_buffer_in(sram_dequeue_dram_start_buffer_in),
        .sram_read_to_dram_first_in(sram_read_to_dram_first_in),
        .sram_dequeue_dram_in(sram_dequeue_dram_in),
        .sram_read_to_dram_rd_in(sram_read_to_dram_rd_in),
        // sram read req
        .sram_read_en(sram_read_en),
        .sram_read_addr(sram_read_addr),
        // sram dequeue
        .sram_dequeue_out(sram_dequeue_out),
        .sram_dequeue_port_out(sram_dequeue_port_out),
        .sram_dequeue_to_dram_out(sram_dequeue_to_dram_out),
        // sram read data in
        .sram_read_data_valid_in(sram_read_data_valid_in),
        .sram_read_data_in(sram_read_data_in),
        // sram read data out
        .sram_read_to_tx_out(sram_read_to_tx_out),
        .sram_read_to_dram_out(sram_read_to_dram_out),
        .sram_read_data_out(sram_read_data_out),
        .sram_read_port_out(sram_read_port_out),
        .sram_read_meta_out(sram_read_meta_out),
        // credits
        .increase_wbuffer_credit(increase_wbuffer_credit),
        .increase_cell_tx_fifo_credit(increase_cell_tx_fifo_credit),
        // stat
        .wbuffer_usage(wbuffer_usage),
        // start signal
        .running(running),
        // debug
        .d_sram_write_addr(d_sram_write_addr)
    );

    always @(posedge clk) begin
        if (~rst_n) begin
            cell_in <= {CELL_DATA_WIDTH/2{2'b01}};
        end
        else begin
            if (cell_valid_in && cell_rd) begin
                cell_in <= cell_in + 1;
            end
        end
    end

    wire [SRAM_ADDR_WIDTH-1:0] sram_voq_len [0:PORT_NUM-1];
    wire [SRAM_ADDR_WIDTH:0] free_sram_cells;
    wire voq_state [0:PORT_NUM-1];

    congestion_manager #(
        .PORT_NUM(PORT_NUM),
        .PORT_WIDTH(PORT_WIDTH),
        .SRAM_ADDR_WIDTH(SRAM_ADDR_WIDTH),
        .STOP_EVICT_TH(3)
    ) congestion_manager_i (
        .clk(clk),
        .rst_n(rst_n),
        // sram enqueue
        .sram_enqueue(sram_dequeue_out),
        .sram_write_en(sram_write_en),
        .sram_enqueue_port(sram_enqueue_port),
        // sram dequeue
        .sram_dequeue(sram_dequeue_out),
        .sram_read_en(sram_read_en),
        .sram_dequeue_port(sram_dequeue_port_out),
        .sram_dequeue_to_dram(sram_dequeue_to_dram_out),
        // congestion control
        .sram_voq_len(sram_voq_len),
        .free_sram_cells(free_sram_cells),
        .voq_state(voq_state),
        // admission control
        .admission_request(pkt_valid && next_pkt),
        .admission_cell_num(cell_num_in),
        .admission_port(port_in),
        .admission_grant_map(admission_grant_map)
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

        sram_read_to_tx_in = 0;
        sram_read_to_dram_in = 0;

        increase_wbuffer_credit = 0;
        increase_cell_tx_fifo_credit = 0;

        sram_read_data_in = 100;
        sram_read_data_valid_in = 0;

        #11;
        rst_n = 1;

        #200;
        fork
            // sram enqueue
            begin
                // pkt in
                pkt_valid = 1;
                cell_valid_in = 1;
                port_in = 0;
                cell_num_in = 3;
                #10;
                port_in = 1;
                #30;
                port_in = 2;
                #30;
                port_in = 3;
                #30
                port_in = 1;
            end
        
            // sram dequeue tx
            begin
                // pd 1, port 0
                #80;
                sram_read_to_tx_in = 1;
                sram_dequeue_tx_port_in = 0;
                sram_dequeue_tx_start_buffer_in = 0;
                sram_dequeue_tx_prefetch_buffer_in = 0;
                sram_dequeue_tx_cell_id_in = 0;
                sram_read_to_tx_first_in = 1;
                sram_dequeue_tx_in = 0;
                #10;
                sram_read_to_tx_in = 1;
                sram_dequeue_tx_port_in = 0;
                sram_dequeue_tx_start_buffer_in = 0;
                sram_dequeue_tx_prefetch_buffer_in = 1;
                sram_dequeue_tx_cell_id_in = 1;
                sram_read_to_tx_first_in = 0;
                sram_dequeue_tx_in = 0;
                #10;
                sram_read_to_tx_in = 1;
                sram_dequeue_tx_port_in = 0;
                sram_dequeue_tx_start_buffer_in = 0;
                sram_dequeue_tx_prefetch_buffer_in = 2;
                sram_dequeue_tx_cell_id_in = 2;
                sram_read_to_tx_first_in = 0;
                sram_dequeue_tx_in = 1;
                // pd 2, port 1
                #10;
                sram_read_to_tx_in = 1;
                sram_dequeue_tx_port_in = 1;
                sram_dequeue_tx_start_buffer_in = 3;
                sram_dequeue_tx_prefetch_buffer_in = 3;
                sram_dequeue_tx_cell_id_in = 3;
                sram_read_to_tx_first_in = 1;
                sram_dequeue_tx_in = 0;
                #10;
                sram_read_to_tx_in = 1;
                sram_dequeue_tx_port_in = 1;
                sram_dequeue_tx_start_buffer_in = 3;
                sram_dequeue_tx_prefetch_buffer_in = 4;
                sram_dequeue_tx_cell_id_in = 4;
                sram_read_to_tx_first_in = 0;
                sram_dequeue_tx_in = 0;
                #10;
                sram_read_to_tx_in = 1;
                sram_dequeue_tx_port_in = 1;
                sram_dequeue_tx_start_buffer_in = 3;
                sram_dequeue_tx_prefetch_buffer_in = 5;
                sram_dequeue_tx_cell_id_in = 5;
                sram_read_to_tx_first_in = 0;
                sram_dequeue_tx_in = 1;
                // pd 3, port 2
                #10;
                sram_read_to_tx_in = 1;
                sram_dequeue_tx_port_in = 2;
                sram_dequeue_tx_start_buffer_in = 6;
                sram_dequeue_tx_prefetch_buffer_in = 6;
                sram_dequeue_tx_cell_id_in = 6;
                sram_read_to_tx_first_in = 1;
                sram_dequeue_tx_in = 0;
                #10;
                sram_read_to_tx_in = 1;
                sram_dequeue_tx_port_in = 2;
                sram_dequeue_tx_start_buffer_in = 6;
                sram_dequeue_tx_prefetch_buffer_in = 7;
                sram_dequeue_tx_cell_id_in = 7;
                sram_read_to_tx_first_in = 0;
                sram_dequeue_tx_in = 0;
                #10;
                sram_read_to_tx_in = 1;
                sram_dequeue_tx_port_in = 2;
                sram_dequeue_tx_start_buffer_in = 6;
                sram_dequeue_tx_prefetch_buffer_in = 8;
                sram_dequeue_tx_cell_id_in = 8;
                sram_read_to_tx_first_in = 0;
                sram_dequeue_tx_in = 1;
                // pd 4, port 3
                #10;
                sram_read_to_tx_in = 1;
                sram_dequeue_tx_port_in = 3;
                sram_dequeue_tx_start_buffer_in = 9;
                sram_dequeue_tx_prefetch_buffer_in = 9;
                sram_dequeue_tx_cell_id_in = 9;
                sram_read_to_tx_first_in = 1;
                sram_dequeue_tx_in = 0;
                #10;
                sram_read_to_tx_in = 1;
                sram_dequeue_tx_port_in = 3;
                sram_dequeue_tx_start_buffer_in = 9;
                sram_dequeue_tx_prefetch_buffer_in = 10;
                sram_dequeue_tx_cell_id_in = 10;
                sram_read_to_tx_first_in = 0;
                sram_dequeue_tx_in = 0;
                #10;
                sram_read_to_tx_in = 1;
                sram_dequeue_tx_port_in = 3;
                sram_dequeue_tx_start_buffer_in = 9;
                sram_dequeue_tx_prefetch_buffer_in = 11;
                sram_dequeue_tx_cell_id_in = 11;
                sram_read_to_tx_first_in = 0;
                sram_dequeue_tx_in = 1;
                #10;
                sram_read_to_tx_in = 0;
                sram_read_to_tx_first_in = 0;
                sram_dequeue_tx_in = 0;
                //pd 5, port 1
                #20;
                sram_read_to_tx_in = 1;
                sram_dequeue_tx_port_in = 1;
                sram_dequeue_tx_start_buffer_in = 12;
                sram_dequeue_tx_prefetch_buffer_in = 12;
                sram_dequeue_tx_cell_id_in = 12;
                sram_read_to_tx_first_in = 1;
                sram_dequeue_tx_in = 0;
                #10;
                sram_read_to_tx_in = 1;
                sram_dequeue_tx_port_in = 1;
                sram_dequeue_tx_start_buffer_in = 12;
                sram_dequeue_tx_prefetch_buffer_in = 13;
                sram_dequeue_tx_cell_id_in = 13;
                sram_read_to_tx_first_in = 0;
                sram_dequeue_tx_in = 0;
                #10;
                sram_read_to_tx_in = 1;
                sram_dequeue_tx_port_in = 1;
                sram_dequeue_tx_start_buffer_in = 12;
                sram_dequeue_tx_prefetch_buffer_in = 14;
                sram_dequeue_tx_cell_id_in = 14;
                sram_read_to_tx_first_in = 0;
                sram_dequeue_tx_in = 1;
                #10;
                sram_read_to_tx_in = 0;
                sram_read_to_tx_first_in = 0;
                sram_dequeue_tx_in = 0;
            end

            // sram dequeue dram
            begin
                // pd 1, port 1
                #260;
                sram_read_to_dram_in = 1;
                sram_dequeue_dram_port_in = 1;
                sram_dequeue_dram_start_buffer_in = 15;
                sram_read_to_dram_first_in = 1;
                sram_dequeue_dram_in = 0;
                #10;
                sram_read_to_dram_in = 1;
                sram_dequeue_dram_port_in = 1;
                sram_dequeue_dram_start_buffer_in = 15;
                sram_read_to_dram_first_in = 0;
                sram_dequeue_dram_in = 0;
                #10;
                sram_read_to_dram_in = 1;
                sram_dequeue_dram_port_in = 1;
                sram_dequeue_dram_start_buffer_in = 15;
                sram_read_to_dram_first_in = 0;
                sram_dequeue_dram_in = 1;
                // pd 2, port 1
                #10;
                sram_read_to_dram_in = 1;
                sram_dequeue_dram_port_in = 1;
                sram_dequeue_dram_start_buffer_in = 2;
                sram_read_to_dram_first_in = 1;
                sram_dequeue_dram_in = 0;
                #10;
                sram_read_to_dram_in = 1;
                sram_dequeue_dram_port_in = 1;
                sram_dequeue_dram_start_buffer_in = 2;
                sram_read_to_dram_first_in = 0;
                sram_dequeue_dram_in = 0;
                #10;
                sram_read_to_dram_in = 1;
                sram_dequeue_dram_port_in = 1;
                sram_dequeue_dram_start_buffer_in = 2;
                sram_read_to_dram_first_in = 0;
                sram_dequeue_dram_in = 1;
                #10;
                sram_read_to_dram_in = 0;
                sram_read_to_dram_first_in = 0;
                sram_dequeue_dram_in = 0;
                // pd 3, port 1
                #20;
                sram_read_to_dram_in = 1;
                sram_dequeue_dram_port_in = 1;
                sram_dequeue_dram_start_buffer_in = 5;
                sram_read_to_dram_first_in = 1;
                sram_dequeue_dram_in = 0;
                #10;
                sram_read_to_dram_in = 1;
                sram_dequeue_dram_port_in = 1;
                sram_dequeue_dram_start_buffer_in = 5;
                sram_read_to_dram_first_in = 0;
                sram_dequeue_dram_in = 0;
                #10;
                sram_read_to_dram_in = 1;
                sram_dequeue_dram_port_in = 1;
                sram_dequeue_dram_start_buffer_in = 5;
                sram_read_to_dram_first_in = 0;
                sram_dequeue_dram_in = 1;
                // pd 4, port 1
                #10;
                sram_read_to_dram_in = 1;
                sram_dequeue_dram_port_in = 1;
                sram_dequeue_dram_start_buffer_in = 8;
                sram_read_to_dram_first_in = 1;
                sram_dequeue_dram_in = 0;
                #10;
                sram_read_to_dram_in = 1;
                sram_dequeue_dram_port_in = 1;
                sram_dequeue_dram_start_buffer_in = 8;
                sram_read_to_dram_first_in = 0;
                sram_dequeue_dram_in = 0;
                #10;
                sram_read_to_dram_in = 1;
                sram_dequeue_dram_port_in = 1;
                sram_dequeue_dram_start_buffer_in = 8;
                sram_read_to_dram_first_in = 0;
                sram_dequeue_dram_in = 1;
                #10;
                sram_read_to_dram_in = 0;
                sram_read_to_dram_first_in = 0;
                sram_dequeue_dram_in = 0;
            end

            begin
                #380;
                repeat (6) begin
                    increase_wbuffer_credit = 1;
                    #10;
                    increase_wbuffer_credit = 0;
                    #10;
                end

                #70;
                repeat (6) begin
                    increase_wbuffer_credit = 1;
                    #10;
                    increase_wbuffer_credit = 0;
                    #10;
                end
            end

            begin
                #160;
                increase_cell_tx_fifo_credit = 1;
                #120;
                increase_cell_tx_fifo_credit = 0;
            end

            begin
                #200;
                repeat (12) begin
                    sram_read_data_valid_in = 1;
                    sram_read_data_in += 1;
                    #10;
                end
                sram_read_data_valid_in = 0;
                #20;
                repeat (9) begin
                    sram_read_data_valid_in = 1;
                    sram_read_data_in += 1;
                    #10;
                end
                sram_read_data_valid_in = 0;
                #110;
                repeat (6) begin
                    sram_read_data_valid_in = 1;
                    sram_read_data_in += 1;
                    #10;
                end
                sram_read_data_valid_in = 0;
            end
        join
    end

endmodule