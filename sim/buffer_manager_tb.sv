`timescale 1ns / 1ps

module buffer_manager_tb (

);

    parameter CELL_DATA_WIDTH = 8;
    parameter SRAM_ADDR_WIDTH = 4;
    parameter CELL_NUM_WIDTH = 5;
    parameter PORT_NUM = 4;
    parameter PORT_WIDTH = 4;
    parameter PD_NUM_WIDTH = 64;
    parameter DRAM_BUCKET_ADDR_WIDTH = 4;
    parameter WBUFFER_ADDR_WIDTH = 3;
    parameter HBM_ADDR_WIDTH_PER_AXI_PORT = 23;
    parameter REQ_TYPE_WIDTH = 1;
    parameter PREFETCH_ADDR_WIDTH = 8;
    parameter CELL_ID_WIDTH = 8;
    parameter SRAM_READ_REQ_FIFO_DEPTH = 64;
    parameter RBUFFER_FIFO_DEPTH = 16;
    parameter DRAM_READ_REQ_FIFO_DEPTH = 64;
    parameter READ_DATA_FIFO_DEPTH = 8;
    parameter VOQ_DEPTH_WIDTH = 20;
    parameter PD_CELL_NUM = 3;
    parameter PACKED_PD_NUM = 2;
    parameter STOP_EVICT_TH = 3; // num of cells
    parameter PACKED_CELL_NUM = 6;
    localparam REQ_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + REQ_TYPE_WIDTH;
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
    // sram dequeue to port
    reg sram_read_to_tx_in;
    reg [PORT_WIDTH-1:0] sram_dequeue_tx_port_in;
    reg [SRAM_ADDR_WIDTH-1:0] sram_dequeue_tx_start_buffer_in;
    reg [PREFETCH_ADDR_WIDTH-1:0] sram_dequeue_tx_prefetch_buffer_in;
    reg [CELL_ID_WIDTH-1:0] sram_dequeue_tx_cell_id_in;
    reg sram_read_to_tx_first_in;
    reg sram_dequeue_tx_in;
    // sram dequeue to dram
    reg sram_read_to_dram_in;
    reg [PORT_WIDTH-1:0] sram_dequeue_dram_port_in;
    reg [SRAM_ADDR_WIDTH-1:0] sram_dequeue_dram_start_buffer_in;
    reg sram_read_to_dram_first_in;
    reg sram_dequeue_dram_in;
    wire sram_read_to_dram_rd_in;
    // dram enqueue
    wire dram_enqueue;
    wire [PORT_WIDTH-1:0] dram_enqueue_port;
    wire [CELL_NUM_WIDTH-1:0] dram_enqueue_cell_num;
    wire [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_enqueue_bucket;
    // dram dequeue
    reg dram_read_en;
    reg [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_dequeue_bucket;
    reg [PORT_WIDTH-1:0] dram_dequeue_port;
    reg [PREFETCH_ADDR_WIDTH-1:0] dram_dequeue_prefetch_buffer;
    reg [CELL_ID_WIDTH-1:0] dram_dequeue_cell_id;
    // interface of dram
    wire [CELL_DATA_WIDTH-1:0] wdata_out;
    wire wdata_valid_out;
    reg wdata_rd_out;
    wire [REQ_WIDTH-1:0] req_out;
    wire req_valid_out;
    reg req_rd_out;
    reg [CELL_DATA_WIDTH-1:0] rdata_in;
    reg rdata_valid_in;
    wire rdata_rd_in;
    // sram write req
    wire sram_write_en;
    wire [SRAM_ADDR_WIDTH-1:0] sram_write_addr;
    wire [CELL_DATA_WIDTH-1:0] sram_write_data;
    // sram read req
    wire sram_read_en;
    wire [SRAM_ADDR_WIDTH-1:0] sram_read_addr;
    // sram read data
    reg sram_read_data_valid_in;
    reg [CELL_DATA_WIDTH-1:0] sram_read_data_in;
    wire [CELL_DATA_WIDTH-1:0] sram_read_data_out;
    wire [SRAM_READ_META_WIDTH-1:0] sram_read_meta_out;
    wire sram_read_to_tx_out;
    // dram read data
    wire [CELL_DATA_WIDTH-1:0] dram_read_data_out;
    wire [SRAM_READ_META_WIDTH-1:0] dram_read_meta_out;
    wire dram_read_to_tx;
    reg dram_read_to_tx_rd_out;
    // congestion manager
    wire [PD_NUM_WIDTH-1:0] total_pkt;
    wire [PD_NUM_WIDTH-1:0] accepted_pkt;
    wire [PD_NUM_WIDTH-1:0] dropped_pkt [0:PORT_NUM-1];
    wire [PD_NUM_WIDTH-1:0] total_dropped_pkt;
    // wire [PD_NUM_WIDTH-1:0] sram_buffered_pd;
    // wire [PD_NUM_WIDTH-1:0] dram_buffered_pd;
    wire [SRAM_ADDR_WIDTH:0] free_sram_cells;
    wire [SRAM_ADDR_WIDTH-1:0] sram_voq_len [0:PORT_NUM-1];
    wire [VOQ_DEPTH_WIDTH-1:0] voq_len [0:PORT_NUM-1]; // numbered as cells
    wire [VOQ_DEPTH_WIDTH-1:0] dram_voq_len [0:PORT_NUM-1]; // numbered as cells
    wire voq_state [0:PORT_NUM-1];
    // credits manager
    reg increase_cell_tx_fifo_credit;
    wire increase_dram_voq_credit [0:PORT_NUM-1];
    // stat
    wire [WBUFFER_ADDR_WIDTH:0] wbuffer_usage;
    // start signal
    wire running;

    wire req_type;
    wire [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] req_addr;

    assign {req_addr, req_type} = req_out;

    buffer_manager #(
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .SRAM_ADDR_WIDTH(SRAM_ADDR_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .PORT_NUM(PORT_NUM),
        .PORT_WIDTH(PORT_WIDTH),
        .PD_NUM_WIDTH(PD_NUM_WIDTH),
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .WBUFFER_ADDR_WIDTH(WBUFFER_ADDR_WIDTH),
        .HBM_ADDR_WIDTH_PER_AXI_PORT(HBM_ADDR_WIDTH_PER_AXI_PORT),
        .REQ_TYPE_WIDTH(REQ_TYPE_WIDTH),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .CELL_ID_WIDTH(CELL_ID_WIDTH),
        .SRAM_READ_REQ_FIFO_DEPTH(SRAM_READ_REQ_FIFO_DEPTH),
        .RBUFFER_FIFO_DEPTH(RBUFFER_FIFO_DEPTH),
        .DRAM_READ_REQ_FIFO_DEPTH(DRAM_READ_REQ_FIFO_DEPTH),
        .READ_DATA_FIFO_DEPTH(READ_DATA_FIFO_DEPTH),
        .VOQ_DEPTH_WIDTH(VOQ_DEPTH_WIDTH),
        .PD_CELL_NUM(PD_CELL_NUM),
        .PACKED_PD_NUM(PACKED_PD_NUM),
        .PACKED_CELL_NUM(PACKED_CELL_NUM),
        .STOP_EVICT_TH(STOP_EVICT_TH)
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
        // dram enqueue
        .dram_enqueue(dram_enqueue),
        .dram_enqueue_port(dram_enqueue_port),
        .dram_enqueue_cell_num(dram_enqueue_cell_num),
        .dram_enqueue_bucket(dram_enqueue_bucket),
        // dram dequeue
        .dram_read_en(dram_read_en),
        .dram_dequeue_bucket(dram_dequeue_bucket),
        .dram_dequeue_port(dram_dequeue_port),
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
        // sram write req
        .sram_write_en(sram_write_en),
        .sram_write_addr(sram_write_addr),
        .sram_write_data(sram_write_data),
        // sram read req
        .sram_read_en(sram_read_en),
        .sram_read_addr(sram_read_addr),
        // sram read data
        .sram_read_data_valid_in(sram_read_data_valid_in),
        .sram_read_data_in(sram_read_data_in),
        .sram_read_data_out(sram_read_data_out),
        .sram_read_meta_out(sram_read_meta_out),
        .sram_read_to_tx_out(sram_read_to_tx_out),
        // dram read data
        .dram_read_data_out(dram_read_data_out),
        .dram_read_meta_out(dram_read_meta_out),
        .dram_read_to_tx(dram_read_to_tx),
        .dram_read_to_tx_rd_out(dram_read_to_tx_rd_out),
        // congestion manager
        .total_pkt(total_pkt),
        .accepted_pkt(accepted_pkt),
        .dropped_pkt(dropped_pkt),
        .total_dropped_pkt(total_dropped_pkt),
        // .sram_buffered_pd(sram_buffered_pd),
        // .dram_buffered_pd(dram_buffered_pd),
        .free_sram_cells(free_sram_cells),
        .sram_voq_len(sram_voq_len),
        .voq_len(voq_len),
        .dram_voq_len(dram_voq_len),
        .voq_state(voq_state),
        // credits manager
        .increase_cell_tx_fifo_credit(increase_cell_tx_fifo_credit),
        .increase_dram_voq_credit(increase_dram_voq_credit),
        // stat
        .wbuffer_usage(wbuffer_usage),
        // start signal
        .running(running)
    );

    always @(posedge clk) begin
        if (~rst_n) begin
            cell_in <= 100;
        end
        else begin
            cell_in <= cell_in + 1;
        end
    end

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
        cell_num_in = 3;
        pkt_valid = 0;
        
        sram_read_to_tx_in = 0;
        sram_read_to_dram_in = 0;
        dram_read_en = 0;
        
        rdata_in = 100;

        wdata_rd_out = 1;
        req_rd_out = 1;
        rdata_valid_in = 0;

        dram_read_to_tx_rd_out = 1;

        increase_cell_tx_fifo_credit = 0;

        sram_read_data_valid_in = 0;
        sram_read_data_in = 100;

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

            // dram dequeue
            begin
                #500;
                dram_read_en = 1;
                dram_dequeue_bucket = 0;
                dram_dequeue_port = 1;
                dram_dequeue_prefetch_buffer = 24;
                dram_dequeue_cell_id = 24;
                #10;
                repeat (PACKED_CELL_NUM-1) begin
                    dram_read_en = 1;
                    dram_dequeue_bucket = 0;
                    dram_dequeue_port = 1;
                    dram_dequeue_prefetch_buffer += 1;
                    dram_dequeue_cell_id += 1;
                    #10;
                end
                dram_read_en = 0;
                #90;
                repeat (PACKED_CELL_NUM) begin
                    dram_read_en = 1;
                    dram_dequeue_bucket = 1;
                    dram_dequeue_port = 1;
                    dram_dequeue_prefetch_buffer += 1;
                    dram_dequeue_cell_id += 1;
                    #10;
                end
                dram_read_en = 0;
            end

            // rdata in
            begin
                #630;
                repeat (PACKED_CELL_NUM) begin
                    rdata_in += 1;
                    rdata_valid_in = 1;
                    #10;
                    rdata_valid_in = 0;
                    #10;
                end
            end

            begin
                #160;
                increase_cell_tx_fifo_credit = 1;
                #120;
                increase_cell_tx_fifo_credit = 0;
                #20;
                increase_cell_tx_fifo_credit = 1;
                #30;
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
                #160;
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