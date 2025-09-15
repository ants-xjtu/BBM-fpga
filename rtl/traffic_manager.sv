`timescale 1ns / 1ps

module traffic_manager #(
    parameter PD_WIDTH = 40,
    parameter CELL_DATA_WIDTH = 4096,
    parameter SRAM_ADDR_WIDTH = 12,
    parameter CELL_NUM_WIDTH = 5,
    parameter PORT_NUM = 16,
    parameter PORT_WIDTH = 4,
    parameter PD_NUM_WIDTH = 64,
    parameter AXI_PORT_NUM = 8,
    parameter AXI_PORT_WIDTH = 4,
    parameter DRAM_BUCKET_ADDR_WIDTH = 16,
    parameter TXN_DATA_WIDTH = 512,
    parameter WBUFFER_ADDR_WIDTH = 8,
    parameter HBM_ADDR_WIDTH_PER_AXI_PORT = 23,
    parameter REQ_TYPE_WIDTH = 1,
    parameter BURST_LENGTH = 4,
    parameter PREFETCH_ADDR_WIDTH = 10,
    parameter CELL_ID_WIDTH = 64,
    parameter HBM_DATA_WIDTH = 256,
    parameter SRAM_READ_REQ_FIFO_DEPTH = 32,
    parameter RBUFFER_FIFO_DEPTH = 32,
    parameter DRAM_READ_REQ_FIFO_DEPTH = 256,
    parameter DRAM_WRITE_REQ_FIFO_DEPTH = 256,
    parameter WBUFFER_READ_REQ_FIFO_DEPTH = 256,
    parameter DRAM_VOQ_FIFO_DEPTH = 65536,
    parameter SRAM_VOQ_FIFO_DEPTH = 2048,
    parameter PORT_TX_FIFO_DEPTH = 64,
    parameter READ_DATA_FIFO_DEPTH = 32,
    parameter PACKED_CELL_NUM = 30,
    parameter CONGEST_HIGH_TH = 3072,
    parameter CONGEST_LOW_TH = 512,
    parameter string PORT_RATE = "100G",
    localparam REQ_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + REQ_TYPE_WIDTH + BURST_LENGTH,
    localparam SRAM_READ_META_WIDTH = PREFETCH_ADDR_WIDTH + CELL_ID_WIDTH,
    parameter TCQ = 1
) (
    // clock and reset
    input clk,
    input rst_n,
    // pkt in
    input [CELL_DATA_WIDTH-1:0] cell_in,
    input cell_valid_in,
    output cell_rd,
    input [PORT_WIDTH-1:0] port_in,
    input [CELL_NUM_WIDTH-1:0] cell_num_in,
    input pkt_valid,
    output next_pkt,
    // pkt out
    output pd_tx,
    output [PORT_WIDTH-1:0] port_tx,
    output cell_tx,
    // interface of dram
    output [TXN_DATA_WIDTH-1:0] wdata_out [0:AXI_PORT_NUM-1],
    output wdata_valid_out [0:AXI_PORT_NUM-1],
    input wdata_rd_out [0:AXI_PORT_NUM-1],
    output [REQ_WIDTH-1:0] req_out [0:AXI_PORT_NUM-1],
    output req_valid_out [0:AXI_PORT_NUM-1],
    input req_rd_out [0:AXI_PORT_NUM-1],
    input [TXN_DATA_WIDTH-1:0] rdata_in [0:AXI_PORT_NUM-1],
    input rdata_valid_in [0:AXI_PORT_NUM-1],
    output rdata_rd_in [0:AXI_PORT_NUM-1],
    // congestion manager
    output [PD_NUM_WIDTH-1:0] total_pd,
    output [PD_NUM_WIDTH-1:0] accepted_pd,
    output [PD_NUM_WIDTH-1:0] dropped_pd,
    output [PD_NUM_WIDTH-1:0] sram_buffered_pd,
    output [PD_NUM_WIDTH-1:0] dram_buffered_pd,
    output [SRAM_ADDR_WIDTH:0] free_sram_cells,
    output [DRAM_BUCKET_ADDR_WIDTH:0] free_dram_buckets,
    output [SRAM_ADDR_WIDTH:0] sram_voq_len [0:PORT_NUM-1],
    output sram_voq_enter_congest_state [0:PORT_NUM-1],
    output sram_voq_remove_congest_state [0:PORT_NUM-1],
    output [1:0] sram_voq_state [0:PORT_NUM-1],
    // credit reg
    output [PREFETCH_ADDR_WIDTH:0] port_tx_credit [0:PORT_NUM-1],
    output [WBUFFER_ADDR_WIDTH:0] sram_to_dram_credit,
    output [$clog2(SRAM_READ_REQ_FIFO_DEPTH):0] sram_read_to_tx_credit,
    output [$clog2(SRAM_READ_REQ_FIFO_DEPTH):0] sram_read_to_dram_credit,
    output [$clog2(DRAM_READ_REQ_FIFO_DEPTH):0] dram_read_to_tx_credit,
    output [$clog2(DRAM_VOQ_FIFO_DEPTH):0] dram_voq_balance [0:PORT_NUM-1],
    output [$clog2(SRAM_VOQ_FIFO_DEPTH):0] sram_voq_balance [0:PORT_NUM-1],
    // start signal
    output reg running, // need reset
    // debug
    output d_buffer_manager_running,
    output d_queue_manager_running,
    output d_sram_to_dram_dequeue_running,
    output d_prefetch_buffer_manager_running,
    output d_sram_to_dram_dequeue,
    output d_sram_read_to_dram,
    output d_dram_enqueue,
    output d_dram_read_en,
    output d_sram_voq_pd_valid [0:PORT_NUM-1],
    output d_sram_voq_pd_rd [0:PORT_NUM-1]
);
    
    // reset tree
    // (* keep = "true" *) reg rst_buffer_manager_n;
    // (* keep = "true" *) reg rst_queue_manager_n;
    // (* keep = "true" *) reg rst_prefetch_buffer_manager_n;
    // (* keep = "true" *) reg rst_sram_to_dram_dequeue_r1_n;
    // (* keep = "true" *) reg rst_sram_to_dram_dequeue_r2_n;
    // (* keep = "true" *) reg rst_sram_to_dram_dequeue_r3_n;

    // always @(posedge clk) begin
    //     rst_buffer_manager_n <= #TCQ rst_n;
    //     rst_queue_manager_n <= #TCQ rst_n;
    //     rst_prefetch_buffer_manager_n <= #TCQ rst_n;

    //     rst_sram_to_dram_dequeue_r1_n <= #TCQ rst_n;
    //     rst_sram_to_dram_dequeue_r2_n <= #TCQ rst_sram_to_dram_dequeue_r1_n;
    //     rst_sram_to_dram_dequeue_r3_n <= #TCQ rst_sram_to_dram_dequeue_r2_n;
    // end

    // sram enqueue
    wire sram_enqueue;
    wire [PORT_WIDTH-1:0] sram_enqueue_port;
    wire [CELL_NUM_WIDTH-1:0] sram_enqueue_cell_num;
    wire [SRAM_ADDR_WIDTH-1:0] sram_enqueue_start_buffer;

    // dram enqueue
    wire dram_enqueue;
    wire [PORT_WIDTH-1:0] dram_enqueue_port;
    wire [CELL_NUM_WIDTH-1:0] dram_enqueue_cell_num;
    wire [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_enqueue_bucket;
    wire [WBUFFER_ADDR_WIDTH-1:0] dram_enqueue_wbuffer;

    // sram dequeue
    wire sram_read_to_tx;
    wire [PORT_WIDTH-1:0] sram_dequeue_tx_port;
    wire [CELL_NUM_WIDTH-1:0] sram_dequeue_tx_cell_num;
    wire [SRAM_ADDR_WIDTH-1:0] sram_dequeue_tx_start_buffer;
    wire [PREFETCH_ADDR_WIDTH-1:0] sram_dequeue_tx_prefetch_buffer;
    wire [CELL_ID_WIDTH-1:0] sram_dequeue_tx_cell_id;
    wire sram_read_to_tx_first;
    wire sram_dequeue_tx;

    wire sram_read_to_dram;
    wire [PORT_WIDTH-1:0] sram_dequeue_dram_port;
    wire [CELL_NUM_WIDTH-1:0] sram_dequeue_dram_cell_num;
    wire [SRAM_ADDR_WIDTH-1:0] sram_dequeue_dram_start_buffer;
    wire sram_read_to_dram_first;
    wire sram_dequeue_dram;

    // dram dequeue
    wire dram_read_en;
    wire [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_dequeue_bucket;
    wire [WBUFFER_ADDR_WIDTH-1:0] dram_dequeue_wbuffer;
    wire [PORT_WIDTH-1:0] dram_dequeue_port;
    wire [CELL_NUM_WIDTH-1:0] dram_dequeue_cell_num;
    wire [PREFETCH_ADDR_WIDTH-1:0] dram_dequeue_prefetch_buffer;
    wire [CELL_ID_WIDTH-1:0] dram_dequeue_cell_id;

    // sram read data
    wire [CELL_DATA_WIDTH-1:0] sram_read_data;
    wire [SRAM_READ_META_WIDTH-1:0] sram_read_meta;
    wire sram_read_to_tx_out;
    wire sram_read_to_tx_rd_out;

    // dram read data
    wire [CELL_DATA_WIDTH-1:0] dram_read_data;
    wire [SRAM_READ_META_WIDTH-1:0] dram_read_meta;
    wire dram_read_to_tx;
    wire dram_read_to_tx_rd;

    // credits
    reg increase_port_tx_credit [0:PORT_NUM-1];
    reg [PREFETCH_ADDR_WIDTH:0] port_tx_credit_received [0:PORT_NUM-1];
    wire increase_sram_to_dram_credit;
    wire [WBUFFER_ADDR_WIDTH:0] sram_to_dram_credit_received;
    wire increase_sram_read_to_tx_credit;
    wire [$clog2(SRAM_READ_REQ_FIFO_DEPTH):0] sram_read_to_tx_credit_received;
    wire increase_sram_read_to_dram_credit;
    wire [$clog2(SRAM_READ_REQ_FIFO_DEPTH):0] sram_read_to_dram_credit_received;
    wire increase_dram_read_to_tx_credit;
    wire [$clog2(DRAM_READ_REQ_FIFO_DEPTH):0] dram_read_to_tx_credit_received;
    wire alloc_dram_bucket;

    // start signal
    wire buffer_manager_running;
    wire queue_manager_running;
    wire sram_to_dram_dequeue_running;
    wire prefetch_buffer_manager_running;

    // sram to dram dequeue
    wire sram_to_dram_dequeue;
    wire [PD_WIDTH-1:0] pd_to_dram;
    wire pd_to_dram_rd;

    // port tx dequeue
    wire port_tx_dequeue;
    wire [PD_WIDTH-1:0] pd_to_tx;
    wire pd_to_tx_rd;

    // debug
    assign d_buffer_manager_running = buffer_manager_running;
    assign d_queue_manager_running = queue_manager_running;
    assign d_sram_to_dram_dequeue_running = sram_to_dram_dequeue_running;
    assign d_prefetch_buffer_manager_running = prefetch_buffer_manager_running;
    assign d_sram_read_to_dram = sram_read_to_dram;
    assign d_sram_to_dram_dequeue = sram_to_dram_dequeue;
    assign d_dram_enqueue = dram_enqueue;
    assign d_dram_read_en = dram_read_en;

    always @(posedge clk) begin
        if (~rst_n) begin
            running <= #TCQ 0;
        end
        else begin
            running <= #TCQ buffer_manager_running &
                queue_manager_running &
                sram_to_dram_dequeue_running &
                prefetch_buffer_manager_running;
        end
    end

    integer i;
    always @(*) begin
        if (cell_tx) begin
            for (i = 0; i < PORT_NUM; i++) begin
                if (port_tx == i) begin
                    increase_port_tx_credit[i] = 1'b1;
                    port_tx_credit_received[i] = 1;
                end
                else begin
                    increase_port_tx_credit[i] = 1'b0;
                    port_tx_credit_received[i] = 0;
                end
            end
        end
        else begin
            for (i = 0; i < PORT_NUM; i++) begin
                increase_port_tx_credit[i] = 1'b0;
                port_tx_credit_received[i] = 0;
            end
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
        .CONGEST_LOW_TH(CONGEST_LOW_TH),
        .TCQ(TCQ)
    ) buffer_manager_i (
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
        // sram dequeue
        .sram_read_to_tx_in(sram_read_to_tx),
        .sram_dequeue_tx_port_in(sram_dequeue_tx_port),
        .sram_dequeue_tx_cell_num_in(sram_dequeue_tx_cell_num),
        .sram_dequeue_tx_start_buffer_in(sram_dequeue_tx_start_buffer),
        .sram_dequeue_tx_prefetch_buffer_in(sram_dequeue_tx_prefetch_buffer),
        .sram_dequeue_tx_cell_id_in(sram_dequeue_tx_cell_id),
        .sram_read_to_tx_first_in(sram_read_to_tx_first),
        .sram_dequeue_tx_in(sram_dequeue_tx),
        .sram_read_to_dram_in(sram_read_to_dram),
        .sram_dequeue_dram_port_in(sram_dequeue_dram_port),
        .sram_dequeue_dram_cell_num_in(sram_dequeue_dram_cell_num),
        .sram_dequeue_dram_start_buffer_in(sram_dequeue_dram_start_buffer),
        .sram_read_to_dram_first_in(sram_read_to_dram_first),
        .sram_dequeue_dram_in(sram_dequeue_dram),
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
        .sram_read_data_out(sram_read_data),
        .sram_read_meta_out(sram_read_meta),
        .sram_read_to_tx_out(sram_read_to_tx_out),
        .sram_read_to_tx_rd_out(sram_read_to_tx_rd_out),
        // dram read data
        .dram_read_data_out(dram_read_data),
        .dram_read_meta_out(dram_read_meta),
        .dram_read_to_tx(dram_read_to_tx),
        .dram_read_to_tx_rd_out(dram_read_to_tx_rd),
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
        .alloc_dram_bucket(alloc_dram_bucket),
        // start signal
        .running(buffer_manager_running)
    );

    queue_manager #(
        .PD_WIDTH(PD_WIDTH),
        .PORT_NUM(PORT_NUM),
        .PORT_WIDTH(PORT_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .SRAM_ADDR_WIDTH(SRAM_ADDR_WIDTH),
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .WBUFFER_ADDR_WIDTH(WBUFFER_ADDR_WIDTH),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .SRAM_READ_REQ_FIFO_DEPTH(SRAM_READ_REQ_FIFO_DEPTH),
        .DRAM_READ_REQ_FIFO_DEPTH(DRAM_READ_REQ_FIFO_DEPTH),
        .DRAM_VOQ_FIFO_DEPTH(DRAM_VOQ_FIFO_DEPTH),
        .SRAM_VOQ_FIFO_DEPTH(SRAM_VOQ_FIFO_DEPTH),
        .PACKED_CELL_NUM(PACKED_CELL_NUM),
        .TCQ(TCQ)
    ) queue_manager_i (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // sram enqueue
        .sram_enqueue(sram_enqueue),
        .sram_enqueue_port(sram_enqueue_port),
        .sram_enqueue_cell_num(sram_enqueue_cell_num),
        .sram_enqueue_start_buffer(sram_enqueue_start_buffer),
        // dram enqueue
        .dram_enqueue(dram_enqueue),
        .dram_enqueue_port(dram_enqueue_port),
        .dram_enqueue_cell_num(dram_enqueue_cell_num),
        .dram_enqueue_bucket(dram_enqueue_bucket),
        .dram_enqueue_wbuffer(dram_enqueue_wbuffer),
        // sram to dram dequeue
        .sram_to_dram_dequeue(sram_to_dram_dequeue),
        .pd_to_dram(pd_to_dram),
        .pd_to_dram_rd(pd_to_dram_rd),
        // port tx dequeue
        .port_tx_dequeue(port_tx_dequeue),
        .pd_to_tx(pd_to_tx),
        .pd_to_tx_rd(pd_to_tx_rd),
        // credit receive
        .increase_port_tx_credit(increase_port_tx_credit),
        .port_tx_credit_received(port_tx_credit_received),
        .increase_sram_to_dram_credit(increase_sram_to_dram_credit),
        .sram_to_dram_credit_received(sram_to_dram_credit_received),
        .increase_sram_read_to_tx_credit(increase_sram_read_to_tx_credit),
        .sram_read_to_tx_credit_received(sram_read_to_tx_credit_received),
        .increase_sram_read_to_dram_credit(increase_sram_read_to_dram_credit),
        .sram_read_to_dram_credit_received(sram_read_to_dram_credit_received),
        .increase_dram_read_to_tx_credit(increase_dram_read_to_tx_credit),
        .dram_read_to_tx_credit_received(dram_read_to_tx_credit_received),
        .free_dram_buckets(free_dram_buckets),
        .alloc_dram_bucket(alloc_dram_bucket),
        // credit reg
        .port_tx_credit(port_tx_credit),
        .sram_to_dram_credit(sram_to_dram_credit),
        .sram_read_to_tx_credit(sram_read_to_tx_credit),
        .sram_read_to_dram_credit(sram_read_to_dram_credit),
        .dram_read_to_tx_credit(dram_read_to_tx_credit),
        .dram_voq_balance(dram_voq_balance),
        .sram_voq_balance(sram_voq_balance),
        // queue state switch
        .sram_voq_enter_congest_state(sram_voq_enter_congest_state),
        .sram_voq_remove_congest_state(sram_voq_remove_congest_state),
        .sram_voq_state(sram_voq_state),
        // start signal
        .running(queue_manager_running),
        .d_sram_voq_pd_valid(d_sram_voq_pd_valid),
        .d_sram_voq_pd_rd(d_sram_voq_pd_rd)
    );

    sram_to_dram_dequeue #(
        .PD_WIDTH(PD_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .SRAM_ADDR_WIDTH(SRAM_ADDR_WIDTH),
        .PORT_NUM(PORT_NUM),
        .PORT_WIDTH(PORT_WIDTH),
        .TCQ(TCQ)
    ) sram_to_dram_dequeue_i (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // pd in
        .pd_in(pd_to_dram),
        .pd_valid_in(sram_to_dram_dequeue),
        .pd_in_rd(pd_to_dram_rd),
        // sram dequeue
        .sram_read_to_dram(sram_read_to_dram),
        .sram_dequeue_dram_port(sram_dequeue_dram_port),
        .sram_dequeue_dram_cell_num(sram_dequeue_dram_cell_num),
        .sram_dequeue_dram_start_buffer(sram_dequeue_dram_start_buffer),
        .sram_read_to_dram_first(sram_read_to_dram_first),
        .sram_dequeue_dram(sram_dequeue_dram),
        // start signal
        .running(sram_to_dram_dequeue_running)
    );

    prefetch_buffer_manager #(
        .PD_WIDTH(PD_WIDTH),
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .SRAM_ADDR_WIDTH(SRAM_ADDR_WIDTH),
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .WBUFFER_ADDR_WIDTH(WBUFFER_ADDR_WIDTH),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .CELL_ID_WIDTH(CELL_ID_WIDTH),
        .PORT_TX_FIFO_DEPTH(PORT_TX_FIFO_DEPTH),
        .PORT_NUM(PORT_NUM),
        .PORT_WIDTH(PORT_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .READ_DATA_FIFO_DEPTH(READ_DATA_FIFO_DEPTH),
        .PACKED_CELL_NUM(PACKED_CELL_NUM),
        .PORT_RATE(PORT_RATE),
        .TCQ(TCQ)
    ) prefetch_buffer_manager_i (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // pd in
        .pd_in(pd_to_tx),
        .pd_valid_in(port_tx_dequeue),
        .pd_rd(pd_to_tx_rd),
        // pd out
        .pd_tx(pd_tx),
        .port_tx(port_tx),
        .cell_tx(cell_tx),
        // cell in
        .sram_read_data_in(sram_read_data),
        .sram_read_meta_in(sram_read_meta),
        .sram_read_to_tx_in(sram_read_to_tx_out),
        .sram_read_to_tx_rd_in(sram_read_to_tx_rd_out),
        .dram_read_data_in(dram_read_data),
        .dram_read_meta_in(dram_read_meta),
        .dram_read_to_tx_in(dram_read_to_tx),
        .dram_read_to_tx_rd_in(dram_read_to_tx_rd),
        // sram read
        .sram_read_to_tx(sram_read_to_tx),
        .sram_dequeue_tx_port(sram_dequeue_tx_port),
        .sram_dequeue_tx_cell_num(sram_dequeue_tx_cell_num),
        .sram_dequeue_tx_start_buffer(sram_dequeue_tx_start_buffer),
        .sram_dequeue_tx_prefetch_buffer(sram_dequeue_tx_prefetch_buffer),
        .sram_dequeue_tx_cell_id(sram_dequeue_tx_cell_id),
        .sram_read_to_tx_first(sram_read_to_tx_first),
        .sram_dequeue_tx(sram_dequeue_tx),
        // dram read
        .dram_read_en(dram_read_en),
        .dram_dequeue_bucket(dram_dequeue_bucket),
        .dram_dequeue_wbuffer(dram_dequeue_wbuffer),
        .dram_dequeue_port(dram_dequeue_port),
        .dram_dequeue_cell_num(dram_dequeue_cell_num),
        .dram_dequeue_prefetch_buffer(dram_dequeue_prefetch_buffer),
        .dram_dequeue_cell_id(dram_dequeue_cell_id),
        // start signal
        .running(prefetch_buffer_manager_running)
    );

endmodule