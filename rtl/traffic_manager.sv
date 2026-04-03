`timescale 1ns / 1ps

module traffic_manager #(
    parameter PD_WIDTH = 32,
    parameter CELL_DATA_WIDTH = 4096,
    parameter SRAM_ADDR_WIDTH = 12,
    parameter CELL_NUM_WIDTH = 5,
    parameter PORT_NUM = 8,
    parameter PORT_WIDTH = 3,
    parameter PD_NUM_WIDTH = 32,
    parameter DRAM_BUCKET_ADDR_WIDTH = 14,
    parameter WBUFFER_ADDR_WIDTH = 7,
    parameter HBM_ADDR_WIDTH_PER_AXI_PORT = 23,
    parameter PREFETCH_ADDR_WIDTH = 9,
    parameter SRAM_READ_REQ_FIFO_DEPTH = 512,
    parameter DRAM_READ_REQ_FIFO_DEPTH = 512,
    parameter DRAM_VOQ_FIFO_DEPTH = 1 << 11,
    parameter SRAM_VOQ_FIFO_DEPTH = 1 << 10,
    parameter PORT_TX_FIFO_DEPTH = 32,
    parameter READ_DATA_FIFO_DEPTH = 64,
    parameter PACKED_PD_NUM = 2,
    parameter PD_CELL_NUM = 4,
    parameter VOQ_DEPTH_WIDTH = 15,
    parameter MAX_DRAM_VOQ_DEPTH = 1 << 11,
    parameter STOP_EVICT_TH = 20, // num of pkts
    parameter AQM_DROP_TH = 1 << 13, // 8k pkts
    parameter string PORT_RATE = "100G",
    localparam REQ_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + 1,
    localparam SRAM_READ_META_WIDTH = PREFETCH_ADDR_WIDTH,
    parameter TCQ = 1
) (
    // debug
    output d_decrease_egress_buffer_credit [0:PORT_NUM-1],
    output [PREFETCH_ADDR_WIDTH:0] d_egress_buffer_balance [0:PORT_NUM-1],
    output [SRAM_ADDR_WIDTH:0] d_drop_th,
    output [SRAM_ADDR_WIDTH:0] d_evict_th,
    output d_bm_running,
    output d_qm_running,
    output d_s2d_running,
    output d_pb_running,
    output d_cell_prefetch_write_en,
    output [PREFETCH_ADDR_WIDTH-1:0] d_cell_prefetch_write_addr,
    output d_cell_prefetch_read_en,
    output [PREFETCH_ADDR_WIDTH-1:0] d_cell_prefetch_read_addr,
    output d_cell_rdy_map,
    output d_update_map,
    output d_dram_write_en,
    output d_dram_enqueue,
    output d_wbuffer_hit,
    output d_req_checked_valid,
    output d_req_checked_type,
    output [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] d_tag_lhs,
    output d_tag_lhs_valid,
    output [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] d_tag_rhs,
    output d_tag_rhs_valid,
    output [WBUFFER_ADDR_WIDTH-1:0] d_sched_wbuffer_addr,
    output [WBUFFER_ADDR_WIDTH-1:0] d_wr_wbuffer_addr,
    output [WBUFFER_ADDR_WIDTH-1:0] d_next_wbuffer_addr,
    output d_alloc_wbuffer,
    output [31:0] d_wbuffer_hit_cnt,
    output [DRAM_BUCKET_ADDR_WIDTH-1:0] d_next_dram_bucket_addr,
    output [WBUFFER_ADDR_WIDTH:0] d_wbuffer_read_queue_len,
    output [WBUFFER_ADDR_WIDTH+1:0] d_dram_write_queue_len,
    output [PREFETCH_ADDR_WIDTH:0] d_dram_read_queue_len,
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
    output [CELL_DATA_WIDTH-1:0] wdata_out,
    output wdata_valid_out,
    input wdata_rd_out,
    output [REQ_WIDTH-1:0] req_out,
    output req_valid_out,
    input req_rd_out,
    input [CELL_DATA_WIDTH-1:0] rdata_in,
    input rdata_valid_in,
    output rdata_rd_in,
    // sram write req
    output sram_write_en,
    output [SRAM_ADDR_WIDTH-1:0] sram_write_addr,
    output [CELL_DATA_WIDTH-1:0] sram_write_data,
    // sram read req
    output sram_read_en,
    output [SRAM_ADDR_WIDTH-1:0] sram_read_addr,
    // sram read data
    input sram_read_data_valid_in,
    input [CELL_DATA_WIDTH-1:0] sram_read_data_in,
    // congestion manager
    output [PD_NUM_WIDTH-1:0] total_pkt,
    output [PD_NUM_WIDTH-1:0] accepted_pkt,
    output [PD_NUM_WIDTH-1:0] dropped_pkt [0:PORT_NUM-1],
    // output [PD_NUM_WIDTH-1:0] sram_buffered_pd,
    // output [PD_NUM_WIDTH-1:0] dram_buffered_pd,
    output [PD_NUM_WIDTH-1:0] total_dropped_pkt,
    output [SRAM_ADDR_WIDTH:0] free_sram_cells,
    output [SRAM_ADDR_WIDTH-1:0] sram_voq_len [0:PORT_NUM-1],
    output [VOQ_DEPTH_WIDTH-1:0] voq_len [0:PORT_NUM-1],
    output [VOQ_DEPTH_WIDTH-1:0] dram_voq_len [0:PORT_NUM-1],
    output voq_state [0:PORT_NUM-1],
    // stat
    output [WBUFFER_ADDR_WIDTH:0] wbuffer_usage,
    // start signal
    output reg running, // need reset

    input start_traffic,
    output [31:0] turn
);

    localparam PACKED_CELL_NUM = PACKED_PD_NUM * PD_CELL_NUM;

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
    wire sram_read_to_tx_first;
    wire sram_dequeue_tx;

    wire sram_read_to_dram;
    wire [PORT_WIDTH-1:0] sram_dequeue_dram_port;
    wire [SRAM_ADDR_WIDTH-1:0] sram_dequeue_dram_start_buffer;
    wire sram_read_to_dram_first;
    wire sram_dequeue_dram;
    wire sram_read_to_dram_rd;

    // dram dequeue
    wire dram_read_en;
    wire [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_dequeue_bucket;
    wire [WBUFFER_ADDR_WIDTH-1:0] dram_dequeue_wbuffer;
    wire [PORT_WIDTH-1:0] dram_dequeue_port;
    wire [PREFETCH_ADDR_WIDTH-1:0] dram_dequeue_prefetch_buffer;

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
    wire increase_cell_tx_fifo_credit;
    wire increase_egress_buffer_credit [0:PORT_NUM-1];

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

    // debug
    assign d_bm_running = buffer_manager_running;
    assign d_qm_running = queue_manager_running;
    assign d_s2d_running = sram_to_dram_dequeue_running;
    assign d_pb_running = prefetch_buffer_manager_running;
    assign d_dram_enqueue = dram_enqueue;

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
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .SRAM_READ_REQ_FIFO_DEPTH(SRAM_READ_REQ_FIFO_DEPTH),
        .DRAM_READ_REQ_FIFO_DEPTH(DRAM_READ_REQ_FIFO_DEPTH),
        .READ_DATA_FIFO_DEPTH(READ_DATA_FIFO_DEPTH),
        .VOQ_DEPTH_WIDTH(VOQ_DEPTH_WIDTH),
        .PD_CELL_NUM(PD_CELL_NUM),
        .PACKED_PD_NUM(PACKED_PD_NUM),
        .PACKED_CELL_NUM(PACKED_CELL_NUM),
        .STOP_EVICT_TH(STOP_EVICT_TH),
        .AQM_DROP_TH(AQM_DROP_TH),
        .TCQ(TCQ)
    ) buffer_manager_i (
        // debug
        .d_drop_th(d_drop_th),
        .d_evict_th(d_evict_th),
        .d_dram_write_en(d_dram_write_en),
        .d_req_checked_valid(d_req_checked_valid),
        .d_req_checked_type(d_req_checked_type),
        .d_wbuffer_hit(d_wbuffer_hit),
        .d_tag_lhs(d_tag_lhs),
        .d_tag_lhs_valid(d_tag_lhs_valid),
        .d_tag_rhs(d_tag_rhs),
        .d_tag_rhs_valid(d_tag_rhs_valid),
        .d_sched_wbuffer_addr(d_sched_wbuffer_addr),
        .d_wr_wbuffer_addr(d_wr_wbuffer_addr),
        .d_next_wbuffer_addr(d_next_wbuffer_addr),
        .d_alloc_wbuffer(d_alloc_wbuffer),
        .d_wbuffer_hit_cnt(d_wbuffer_hit_cnt),
        .d_next_dram_bucket_addr(d_next_dram_bucket_addr),
        .d_wbuffer_read_queue_len(d_wbuffer_read_queue_len),
        .d_dram_write_queue_len(d_dram_write_queue_len),
        .d_dram_read_queue_len(d_dram_read_queue_len),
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
        .sram_read_to_tx_in(sram_read_to_tx),
        .sram_dequeue_tx_port_in(sram_dequeue_tx_port),
        .sram_dequeue_tx_start_buffer_in(sram_dequeue_tx_start_buffer),
        .sram_dequeue_tx_prefetch_buffer_in(sram_dequeue_tx_prefetch_buffer),
        .sram_read_to_tx_first_in(sram_read_to_tx_first),
        .sram_dequeue_tx_in(sram_dequeue_tx),
        // sram dequeue to dram
        .sram_read_to_dram_in(sram_read_to_dram),
        .sram_dequeue_dram_port_in(sram_dequeue_dram_port),
        .sram_dequeue_dram_start_buffer_in(sram_dequeue_dram_start_buffer),
        .sram_read_to_dram_first_in(sram_read_to_dram_first),
        .sram_dequeue_dram_in(sram_dequeue_dram),
        .sram_read_to_dram_rd_in(sram_read_to_dram_rd),
        // dram enqueue
        .dram_enqueue(dram_enqueue),
        .dram_enqueue_port(dram_enqueue_port),
        .dram_enqueue_cell_num(dram_enqueue_cell_num),
        .dram_enqueue_bucket(dram_enqueue_bucket),
        .dram_enqueue_wbuffer(dram_enqueue_wbuffer),
        // dram dequeue
        .dram_read_en(dram_read_en),
        .dram_dequeue_bucket(dram_dequeue_bucket),
        .dram_dequeue_port(dram_dequeue_port),
        .dram_dequeue_prefetch_buffer(dram_dequeue_prefetch_buffer),
        .dram_dequeue_wbuffer(dram_dequeue_wbuffer),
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
        .sram_read_data_out(sram_read_data),
        .sram_read_meta_out(sram_read_meta),
        .sram_read_to_tx_out(sram_read_to_tx_out),
        // dram read data
        .dram_read_data_out(dram_read_data),
        .dram_read_meta_out(dram_read_meta),
        .dram_read_to_tx(dram_read_to_tx),
        .dram_read_to_tx_rd_out(dram_read_to_tx_rd),
        // congestion manager
        .total_pkt(total_pkt),
        .accepted_pkt(accepted_pkt),
        .dropped_pkt(dropped_pkt),
        .total_dropped_pkt(total_dropped_pkt),
        // .sram_buffered_pd(sram_buffered_pd),
        // .dram_buffered_pd(dram_buffered_pd),
        .free_sram_cells(free_sram_cells),
        .sram_voq_len(sram_voq_len),
        .dram_voq_len(dram_voq_len),
        .voq_len(voq_len),
        .voq_state(voq_state),
        // credits manager
        .increase_cell_tx_fifo_credit(increase_cell_tx_fifo_credit),
        // stat
        .wbuffer_usage(wbuffer_usage),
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
        .DRAM_VOQ_FIFO_DEPTH(DRAM_VOQ_FIFO_DEPTH),
        .SRAM_VOQ_FIFO_DEPTH(SRAM_VOQ_FIFO_DEPTH),
        .PD_CELL_NUM(PD_CELL_NUM),
        .PACKED_PD_NUM(PACKED_PD_NUM),
        .PACKED_CELL_NUM(PACKED_CELL_NUM),
        .VOQ_DEPTH_WIDTH(VOQ_DEPTH_WIDTH),
        .MAX_DRAM_VOQ_DEPTH(MAX_DRAM_VOQ_DEPTH),
        .TCQ(TCQ)
    ) queue_manager_i (
        // debug
        .d_decrease_egress_buffer_credit(d_decrease_egress_buffer_credit),
        .d_egress_buffer_balance(d_egress_buffer_balance),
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
        // credit
        .increase_egress_buffer_credit(increase_egress_buffer_credit),
        // voq state
        .voq_state(voq_state),
        .dram_voq_len(dram_voq_len),
        // start signal
        .running(queue_manager_running),

        .turn(turn)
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
        .sram_read_to_dram_rd(sram_read_to_dram_rd),
        .sram_dequeue_dram_port(sram_dequeue_dram_port),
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
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .PORT_TX_FIFO_DEPTH(PORT_TX_FIFO_DEPTH),
        .PORT_NUM(PORT_NUM),
        .PORT_WIDTH(PORT_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .READ_DATA_FIFO_DEPTH(READ_DATA_FIFO_DEPTH),
        .PD_CELL_NUM(PD_CELL_NUM),
        .PORT_RATE(PORT_RATE),
        .WBUFFER_ADDR_WIDTH(WBUFFER_ADDR_WIDTH),
        .TCQ(TCQ)
    ) prefetch_buffer_manager_i (
        // debug
        .d_cell_write_en(d_cell_prefetch_write_en),
        .d_cell_write_addr(d_cell_prefetch_write_addr),
        .d_cell_read_en(d_cell_prefetch_read_en),
        .d_cell_read_addr(d_cell_prefetch_read_addr),
        .d_cell_rdy_map(d_cell_rdy_map),
        .d_update_map(d_update_map),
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
        .sram_dequeue_tx_start_buffer(sram_dequeue_tx_start_buffer),
        .sram_dequeue_tx_prefetch_buffer(sram_dequeue_tx_prefetch_buffer),
        .sram_read_to_tx_first(sram_read_to_tx_first),
        .sram_dequeue_tx(sram_dequeue_tx),
        // dram read
        .dram_read_en(dram_read_en),
        .dram_dequeue_bucket(dram_dequeue_bucket),
        .dram_dequeue_port(dram_dequeue_port),
        .dram_dequeue_prefetch_buffer(dram_dequeue_prefetch_buffer),
        .dram_dequeue_wbuffer(dram_dequeue_wbuffer),
        // credit
        .increase_cell_tx_fifo_credit(increase_cell_tx_fifo_credit),
        .increase_egress_buffer_credit(increase_egress_buffer_credit),
        // start signal
        .running(prefetch_buffer_manager_running)
    );
endmodule
