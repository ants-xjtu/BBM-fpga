`timescale 1ns / 1ps

module buffer_manager_tb (

);

    parameter CELL_DATA_WIDTH = 4096;
    parameter SRAM_ADDR_WIDTH = 4;
    parameter CELL_NUM_WIDTH = 5;
    parameter PORT_NUM = 4;
    parameter PORT_WIDTH = 4;
    parameter PD_NUM_WIDTH = 64;
    parameter AXI_PORT_NUM = 8;
    parameter AXI_PORT_WIDTH = 4;
    parameter DRAM_BUCKET_ADDR_WIDTH = 4;
    parameter TXN_DATA_WIDTH = 512;
    parameter WBUFFER_ADDR_WIDTH = 4;
    parameter HBM_ADDR_WIDTH_PER_AXI_PORT = 23;
    parameter REQ_TYPE_WIDTH = 1;
    parameter BURST_LENGTH = 4;
    parameter PREFETCH_ADDR_WIDTH = 10;
    parameter CELL_ID_WIDTH = 64;
    parameter HBM_DATA_WIDTH = 256;
    parameter SRAM_READ_REQ_FIFO_DEPTH = 16;
    parameter RBUFFER_FIFO_DEPTH = 32;
    parameter DRAM_READ_REQ_FIFO_DEPTH = 256;
    parameter DRAM_WRITE_REQ_FIFO_DEPTH = 256;
    parameter WBUFFER_READ_REQ_FIFO_DEPTH = 256;
    parameter PACKED_CELL_NUM = 6;
    parameter CONGEST_HIGH_TH = 9;
    parameter CONGEST_LOW_TH = 3;
    localparam REQ_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + REQ_TYPE_WIDTH + BURST_LENGTH;
    localparam SRAM_READ_META_WIDTH = PREFETCH_ADDR_WIDTH + CELL_ID_WIDTH;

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
    // sram enqueue
    wire sram_enqueue;
    wire [PORT_WIDTH-1:0] sram_enqueue_port;
    wire [CELL_NUM_WIDTH-1:0] sram_enqueue_cell_num;
    wire [SRAM_ADDR_WIDTH-1:0] sram_enqueue_start_buffer;
    // sram dequeue
    reg sram_read_to_tx_in;
    reg [PORT_WIDTH-1:0] sram_dequeue_tx_port_in;
    reg [CELL_NUM_WIDTH-1:0] sram_dequeue_tx_cell_num_in;
    reg [SRAM_ADDR_WIDTH-1:0] sram_dequeue_tx_start_buffer_in;
    reg [PREFETCH_ADDR_WIDTH-1:0] sram_dequeue_tx_prefetch_buffer_in;
    reg [CELL_ID_WIDTH-1:0] sram_dequeue_tx_cell_id_in;
    reg sram_read_to_tx_first_in;
    reg sram_dequeue_tx_in;
    reg sram_read_to_dram_in;
    reg [PORT_WIDTH-1:0] sram_dequeue_dram_port_in;
    reg [CELL_NUM_WIDTH-1:0] sram_dequeue_dram_cell_num_in;
    reg [SRAM_ADDR_WIDTH-1:0] sram_dequeue_dram_start_buffer_in;
    reg sram_read_to_dram_first_in;
    reg sram_dequeue_dram_in;
    // dram enqueue
    wire dram_enqueue;
    wire [PORT_WIDTH-1:0] dram_enqueue_port;
    wire [CELL_NUM_WIDTH-1:0] dram_enqueue_cell_num;
    wire [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_enqueue_bucket;
    wire [WBUFFER_ADDR_WIDTH-1:0] dram_enqueue_wbuffer;
    // dram dequeue
    reg dram_read_en;
    reg [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_dequeue_bucket;
    reg [WBUFFER_ADDR_WIDTH-1:0] dram_dequeue_wbuffer;
    reg [PORT_WIDTH-1:0] dram_dequeue_port;
    reg [CELL_NUM_WIDTH-1:0] dram_dequeue_cell_num;
    reg [PREFETCH_ADDR_WIDTH-1:0] dram_dequeue_prefetch_buffer;
    reg [CELL_ID_WIDTH-1:0] dram_dequeue_cell_id;
    // interface of dram
    wire [TXN_DATA_WIDTH-1:0] wdata_out [0:AXI_PORT_NUM-1];
    wire wdata_valid_out [0:AXI_PORT_NUM-1];
    reg wdata_rd_out [0:AXI_PORT_NUM-1];
    wire [REQ_WIDTH-1:0] req_out [0:AXI_PORT_NUM-1];
    wire req_valid_out [0:AXI_PORT_NUM-1];
    reg req_rd_out [0:AXI_PORT_NUM-1];
    reg [TXN_DATA_WIDTH-1:0] rdata_in [0:AXI_PORT_NUM-1];
    reg rdata_valid_in [0:AXI_PORT_NUM-1];
    wire rdata_rd_in [0:AXI_PORT_NUM-1];
    // sram read data
    wire [CELL_DATA_WIDTH-1:0] sram_read_data_out;
    wire [SRAM_READ_META_WIDTH-1:0] sram_read_meta_out;
    wire sram_read_to_tx_out;
    reg sram_read_to_tx_rd_out;
    // dram read data
    wire [CELL_DATA_WIDTH-1:0] dram_read_data_out;
    wire [SRAM_READ_META_WIDTH-1:0] dram_read_meta_out;
    wire dram_read_to_tx;
    reg dram_read_to_tx_rd_out;
    // congestion manager
    wire [PD_NUM_WIDTH-1:0] total_pd;
    wire [PD_NUM_WIDTH-1:0] accepted_pd;
    wire [PD_NUM_WIDTH-1:0] dropped_pd;
    wire [PD_NUM_WIDTH-1:0] sram_buffered_pd;
    wire [PD_NUM_WIDTH-1:0] dram_buffered_pd;
    wire [SRAM_ADDR_WIDTH:0] free_sram_cells;
    wire [DRAM_BUCKET_ADDR_WIDTH:0] free_dram_buckets;
    wire [SRAM_ADDR_WIDTH:0] sram_voq_len [0:PORT_NUM-1];
    wire sram_voq_enter_congest_state [0:PORT_NUM-1];
    wire sram_voq_remove_congest_state [0:PORT_NUM-1];
    // credits manager
    wire increase_sram_to_dram_credit;
    wire [WBUFFER_ADDR_WIDTH:0] sram_to_dram_credit_received;
    wire increase_sram_read_to_tx_credit;
    wire [$clog2(SRAM_READ_REQ_FIFO_DEPTH):0] sram_read_to_tx_credit_received;
    wire increase_sram_read_to_dram_credit;
    wire [$clog2(SRAM_READ_REQ_FIFO_DEPTH):0] sram_read_to_dram_credit_received;
    wire increase_dram_read_to_tx_credit;
    wire [$clog2(DRAM_READ_REQ_FIFO_DEPTH):0] dram_read_to_tx_credit_received;
    reg alloc_dram_bucket;
    // start signal
    wire running;
    // debug
    wire d_sram_packet_buffer_running;
    wire d_dram_packet_buffer_running;
    wire d_congestion_manager_running;
    wire [SRAM_ADDR_WIDTH-1:0] d_sram_write_addr;
    wire [SRAM_ADDR_WIDTH-1:0] d_last_free_addr;

    reg req_type [0:AXI_PORT_NUM-1];
    reg [BURST_LENGTH-1:0] burst_length [0:AXI_PORT_NUM-1];
    reg [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] req_addr [0:AXI_PORT_NUM-1];

    integer i;
    always @(*) begin
        for (i = 0; i < AXI_PORT_NUM; i++) begin
            {>>{req_addr[i], req_type[i], burst_length[i]}} = req_out[i];
        end
    end

    buffer_manager #(
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .SRAM_ADDR_WIDTH(SRAM_ADDR_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .PORT_NUM(PORT_NUM),
        .PORT_WIDTH(PORT_WIDTH),
        .PD_NUM_WIDTH(PD_NUM_WIDTH),
        .AXI_PORT_NUM(AXI_PORT_NUM),
        .AXI_PORT_WIDTH(AXI_PORT_WIDTH),
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .TXN_DATA_WIDTH(TXN_DATA_WIDTH),
        .WBUFFER_ADDR_WIDTH(WBUFFER_ADDR_WIDTH),
        .HBM_ADDR_WIDTH_PER_AXI_PORT(HBM_ADDR_WIDTH_PER_AXI_PORT),
        .REQ_TYPE_WIDTH(REQ_TYPE_WIDTH),
        .BURST_LENGTH(BURST_LENGTH),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .CELL_ID_WIDTH(CELL_ID_WIDTH),
        .HBM_DATA_WIDTH(HBM_DATA_WIDTH),
        .SRAM_READ_REQ_FIFO_DEPTH(SRAM_READ_REQ_FIFO_DEPTH),
        .RBUFFER_FIFO_DEPTH(RBUFFER_FIFO_DEPTH),
        .DRAM_READ_REQ_FIFO_DEPTH(DRAM_READ_REQ_FIFO_DEPTH),
        .DRAM_WRITE_REQ_FIFO_DEPTH(DRAM_WRITE_REQ_FIFO_DEPTH),
        .WBUFFER_READ_REQ_FIFO_DEPTH(WBUFFER_READ_REQ_FIFO_DEPTH),
        .PACKED_CELL_NUM(PACKED_CELL_NUM),
        .CONGEST_HIGH_TH(CONGEST_HIGH_TH),
        .CONGEST_LOW_TH(CONGEST_LOW_TH)
    ) UUT (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        .cell_in(cell_in),
        .cell_valid_in(cell_valid_in),
        .cell_rd(cell_rd),
        .port_in(port_in),
        .cell_num_in(cell_num_in),
        .pkt_valid(pkt_valid),
        .next_pkt(next_pkt),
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
        // dram enqueue
        .dram_enqueue(dram_enqueue),
        .dram_enqueue_port(dram_enqueue_port),
        .dram_enqueue_cell_num(dram_enqueue_cell_num),
        .dram_enqueue_bucket(dram_enqueue_bucket),
        .dram_enqueue_wbuffer(dram_enqueue_wbuffer),
        // dram dequeue
        .dram_read_en(dram_read_en),
        .dram_dequeue_bucket(dram_dequeue_bucket),
        .dram_dequeue_wbuffer(dram_dequeue_wbuffer),
        .dram_dequeue_port(dram_dequeue_port),
        .dram_dequeue_cell_num(dram_dequeue_cell_num),
        .dram_dequeue_prefetch_buffer(dram_dequeue_prefetch_buffer),
        .dram_dequeue_cell_id(dram_dequeue_cell_id),
        // interface of dram
        .wdata_out(wdata_out),
        .wdata_valid_out(wdata_valid_out),
        .wdata_rd_out(wdata_rd_out),
        .req_out(req_out),
        .req_valid_out(req_valid_out),
        .req_rd_out(req_rd_out),
        .rdata_in(rdata_in),
        .rdata_valid_in(rdata_valid_in),
        .rdata_rd_in(rdata_rd_in),
        // sram read data
        .sram_read_data_out(sram_read_data_out),
        .sram_read_meta_out(sram_read_meta_out),
        .sram_read_to_tx_out(sram_read_to_tx_out),
        .sram_read_to_tx_rd_out(sram_read_to_tx_rd_out),
        // dram read data
        .dram_read_data_out(dram_read_data_out),
        .dram_read_meta_out(dram_read_meta_out),
        .dram_read_to_tx(dram_read_to_tx),
        .dram_read_to_tx_rd_out(dram_read_to_tx_rd_out),
        // congestion manager
        .total_pd(total_pd),
        .accepted_pd(accepted_pd),
        .dropped_pd(dropped_pd),
        .sram_buffered_pd(sram_buffered_pd),
        .dram_buffered_pd(dram_buffered_pd),
        .free_sram_cells(free_sram_cells),
        .free_dram_buckets(free_dram_buckets),
        .sram_voq_len(sram_voq_len),
        .sram_voq_enter_congest_state(sram_voq_enter_congest_state),
        .sram_voq_remove_congest_state(sram_voq_remove_congest_state),
        // credits manager
        .increase_sram_to_dram_credit(increase_sram_to_dram_credit),
        .sram_to_dram_credit_received(sram_to_dram_credit_received),
        .increase_sram_read_to_tx_credit(increase_sram_read_to_tx_credit),
        .sram_read_to_tx_credit_received(sram_read_to_tx_credit_received),
        .increase_sram_read_to_dram_credit(increase_sram_read_to_dram_credit),
        .sram_read_to_dram_credit_received(sram_read_to_dram_credit_received),
        .increase_dram_read_to_tx_credit(increase_dram_read_to_tx_credit),
        .dram_read_to_tx_credit_received(dram_read_to_tx_credit_received),
        .alloc_dram_bucket,
        // start signal
        .running(running),
        // debug
        .d_sram_packet_buffer_running(d_sram_packet_buffer_running),
        .d_dram_packet_buffer_running(d_dram_packet_buffer_running),
        .d_congestion_manager_running(d_congestion_manager_running),
        .d_sram_write_addr(d_sram_write_addr),
        .d_last_free_addr(d_last_free_addr)
    );

    always begin
        clk = 1;
        #5;
        clk = 0;
        #5;
    end

    initial begin
        $dumpfile("buffer_manager_tb.vcd");
        $dumpvars(0, buffer_manager_tb);
    end

    initial begin
        rst_n = 0;
        cell_valid_in = 0;
        cell_in = {{TXN_DATA_WIDTH/4{4'h1}}, 
            {TXN_DATA_WIDTH/4{4'h2}},
            {TXN_DATA_WIDTH/4{4'h3}},
            {TXN_DATA_WIDTH/4{4'h4}},
            {TXN_DATA_WIDTH/4{4'h5}},
            {TXN_DATA_WIDTH/4{4'h6}},
            {TXN_DATA_WIDTH/4{4'h7}},
            {TXN_DATA_WIDTH/4{4'h8}}};
        cell_num_in = 3;
        pkt_valid = 0;
        sram_read_to_tx_in = 0;
        sram_read_to_dram_in = 0;
        dram_read_en = 0;
        alloc_dram_bucket = 0;
        rdata_in[0] = {TXN_DATA_WIDTH/4{4'h1}};
        rdata_in[1] = {TXN_DATA_WIDTH/4{4'h2}};
        rdata_in[2] = {TXN_DATA_WIDTH/4{4'h3}};
        rdata_in[3] = {TXN_DATA_WIDTH/4{4'h4}};
        rdata_in[4] = {TXN_DATA_WIDTH/4{4'h5}};
        rdata_in[5] = {TXN_DATA_WIDTH/4{4'h6}};
        rdata_in[6] = {TXN_DATA_WIDTH/4{4'h7}};
        rdata_in[7] = {TXN_DATA_WIDTH/4{4'h8}};
        for (i = 0; i < AXI_PORT_NUM; i++) begin
            wdata_rd_out[i] = 1;
            req_rd_out[i] = 1;
            rdata_valid_in[i] = 0;
        end
        sram_read_to_tx_rd_out = 1;
        dram_read_to_tx_rd_out = 1;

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
                #30;
                cell_valid_in = 0;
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
                #360;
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
                #500;
                dram_read_en = 1;
                dram_dequeue_bucket = 0;
                dram_dequeue_wbuffer = 0;
                dram_dequeue_port = 1;
                dram_dequeue_cell_num = 3;
                dram_dequeue_prefetch_buffer = 24;
                dram_dequeue_cell_id = 24;
                #10;
                repeat (5) begin
                    dram_read_en = 1;
                    dram_dequeue_bucket = 0;
                    dram_dequeue_wbuffer = 0;
                    dram_dequeue_port = 1;
                    dram_dequeue_cell_num = 3;
                    dram_dequeue_prefetch_buffer += 1;
                    dram_dequeue_cell_id += 1;
                    #10;
                end
                repeat (6) begin
                    dram_read_en = 1;
                    dram_dequeue_bucket = 1;
                    dram_dequeue_wbuffer = 6;
                    dram_dequeue_port = 1;
                    dram_dequeue_cell_num = 3;
                    dram_dequeue_prefetch_buffer += 1;
                    dram_dequeue_cell_id += 1;
                    #10;
                end
                dram_read_en = 0;
            end

            begin
                #680;
                repeat (6) begin
                    // rdata_in[0] = {TXN_DATA_WIDTH/4{4'h1}};
                    // rdata_in[1] = {TXN_DATA_WIDTH/4{4'h2}};
                    // rdata_in[2] = {TXN_DATA_WIDTH/4{4'h3}};
                    // rdata_in[3] = {TXN_DATA_WIDTH/4{4'h4}};
                    // rdata_in[4] = {TXN_DATA_WIDTH/4{4'h5}};
                    // rdata_in[5] = {TXN_DATA_WIDTH/4{4'h6}};
                    // rdata_in[6] = {TXN_DATA_WIDTH/4{4'h7}};
                    // rdata_in[7] = {TXN_DATA_WIDTH/4{4'h8}};
                    for (i = 0; i < AXI_PORT_NUM; i++) begin
                        rdata_valid_in[i] = 1;
                    end
                    #10;
                end
                for (i = 0; i < AXI_PORT_NUM; i++) begin
                    rdata_valid_in[i] = 0;
                end
            end
        join
    end

endmodule