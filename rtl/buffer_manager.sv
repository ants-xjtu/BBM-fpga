`timescale 1ns / 1ps

module buffer_manager #(
    parameter CELL_DATA_WIDTH = 4096,
    parameter SRAM_ADDR_WIDTH = 12,
    parameter CELL_NUM_WIDTH = 5,
    parameter PORT_NUM = 8,
    parameter PORT_WIDTH = 3,
    parameter PD_NUM_WIDTH = 32,
    parameter DRAM_BUCKET_ADDR_WIDTH = 14,
    parameter HBM_ADDR_WIDTH_PER_AXI_PORT = 23,
    parameter WBUFFER_ADDR_WIDTH = 8,
    parameter PREFETCH_ADDR_WIDTH = 9,
    parameter SRAM_READ_REQ_FIFO_DEPTH = 512,
    parameter DRAM_READ_REQ_FIFO_DEPTH = 512,
    parameter READ_DATA_FIFO_DEPTH = 64,
    parameter VOQ_DEPTH_WIDTH = 15,
    parameter PD_CELL_NUM = 4,
    parameter PACKED_PD_NUM = 4,
    parameter PACKED_CELL_NUM = 16,
    parameter STOP_EVICT_TH = 20, // num of packets
    parameter AQM_DROP_TH = 1 << 13, // 8k pkts
    parameter WBUFFER_CREDITS = 256,
    localparam REQ_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + 1,
    localparam SRAM_READ_META_WIDTH = PREFETCH_ADDR_WIDTH,
    parameter TCQ = 1,
    parameter RANK_WIDTH = 16
)(
    // debug
    output d_req_sched_valid,
    output d_req_sched_rd,
    output d_req_sched_type,
    output d_req_checked_valid,
    output d_req_checked_rd,
    output d_req_checked_type,
    output d_req_splitted_valid,
    output d_req_splitted_rd,
    output d_req_splitted_type,
    output d_req_out_valid,
    output d_req_out_rd,
    output d_req_out_type,

    output d_wbuffer_read_en,
    output d_wbuffer_read_rd,
    output d_wbuffer_read_en_reg,
    output d_increase_wbuffer_credit,
    output d_decrease_wbuffer_credit,
    output [15:0] d_wr_req_cnt,

    output [SRAM_ADDR_WIDTH:0] d_drop_th,
    output [SRAM_ADDR_WIDTH:0] d_evict_th,
    output d_wbuffer_hit,
    // output d_req_checked_valid,
    // output d_req_checked_type,
    output [DRAM_BUCKET_ADDR_WIDTH-1:0] d_tag_lhs,
    output d_tag_lhs_valid,
    output [DRAM_BUCKET_ADDR_WIDTH-1:0] d_tag_rhs,
    output d_tag_rhs_valid,
    output [WBUFFER_ADDR_WIDTH-1:0] d_sched_wbuffer_addr,
    output [WBUFFER_ADDR_WIDTH-1:0] d_wr_wbuffer_addr,
    output [WBUFFER_ADDR_WIDTH-1:0] d_next_wbuffer_addr,
    output d_alloc_wbuffer,
    output [15:0] d_wbuffer_hit_cnt,
    output [DRAM_BUCKET_ADDR_WIDTH-1:0] d_next_dram_bucket_addr,
    output [WBUFFER_ADDR_WIDTH:0] d_wbuffer_read_queue_len,
    output [WBUFFER_ADDR_WIDTH+1:0] d_dram_write_queue_len,
    output [$clog2(DRAM_READ_REQ_FIFO_DEPTH):0] d_dram_read_queue_len,
    output [$clog2(DRAM_READ_REQ_FIFO_DEPTH):0] d_wbuffer_read_meta_queue_len,
    output [WBUFFER_ADDR_WIDTH:0] d_wbuffer_read_data_queue_len,
    output [$clog2(DRAM_READ_REQ_FIFO_DEPTH):0] d_dram_read_meta_queue_len,
    output [WBUFFER_ADDR_WIDTH:0] d_dram_read_data_queue_len,
    output [DRAM_BUCKET_ADDR_WIDTH-1:0] d_wr_dram_addr,
    output d_wbuffer_tag_read_en,
    output [WBUFFER_ADDR_WIDTH-1:0] d_wbuffer_tag_read_addr,
    output [DRAM_BUCKET_ADDR_WIDTH-1:0] d_wr_dram_addr_reg,
    output [WBUFFER_ADDR_WIDTH-1:0] d_wr_wbuffer_addr_reg,
    output d_wr_valid_reg,
    output d_wr_en,
    output d_dram_write_en,
    output d_wbuffer_read_data_valid,
    output d_wbuffer_read_data_rd,
    output d_dram_read_data_valid,
    output d_dram_read_data_rd,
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
    // sram enqueue
    output sram_enqueue,
    output [PORT_WIDTH-1:0] sram_enqueue_port,
    output [CELL_NUM_WIDTH-1:0] sram_enqueue_cell_num,
    output [SRAM_ADDR_WIDTH-1:0] sram_enqueue_start_buffer,
    // sram dequeue to port
    input sram_read_to_tx_in,
    input [PORT_WIDTH-1:0] sram_dequeue_tx_port_in,
    input [SRAM_ADDR_WIDTH-1:0] sram_dequeue_tx_start_buffer_in,
    input [PREFETCH_ADDR_WIDTH-1:0] sram_dequeue_tx_prefetch_buffer_in,
    input sram_read_to_tx_first_in,
    input sram_dequeue_tx_in,
    // sram dequeue to dram
    input sram_read_to_dram_in,
    input [PORT_WIDTH-1:0] sram_dequeue_dram_port_in,
    input [SRAM_ADDR_WIDTH-1:0] sram_dequeue_dram_start_buffer_in,
    input sram_read_to_dram_first_in,
    input sram_dequeue_dram_in,
    output sram_read_to_dram_rd_in,
    // dram enqueue
    output dram_enqueue,
    output [PORT_WIDTH-1:0] dram_enqueue_port,
    output [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_enqueue_bucket,
    output [CELL_NUM_WIDTH-1:0] dram_enqueue_cell_num,
    output [WBUFFER_ADDR_WIDTH-1:0] dram_enqueue_wbuffer,
    // dram dequeue
    input dram_read_en,
    input [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_dequeue_bucket,
    input [PORT_WIDTH-1:0] dram_dequeue_port,
    input [PREFETCH_ADDR_WIDTH-1:0] dram_dequeue_prefetch_buffer,
    input [WBUFFER_ADDR_WIDTH-1:0] dram_dequeue_wbuffer,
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
    output [CELL_DATA_WIDTH-1:0] sram_read_data_out,
    output [SRAM_READ_META_WIDTH-1:0] sram_read_meta_out,
    output sram_read_to_tx_out,
    // dram write req
    output dram_write_en,
    // dram read data
    output [CELL_DATA_WIDTH-1:0] dram_read_data_out,
    output [SRAM_READ_META_WIDTH-1:0] dram_read_meta_out,
    output dram_read_to_tx,
    input dram_read_to_tx_rd_out,
    // congestion manager
    output [PD_NUM_WIDTH-1:0] total_pkt,
    output [PD_NUM_WIDTH-1:0] accepted_pkt,
    output [PD_NUM_WIDTH-1:0] dropped_pkt [0:PORT_NUM-1],
    output [PD_NUM_WIDTH-1:0] total_dropped_pkt,
    // output [PD_NUM_WIDTH-1:0] sram_buffered_pd,
    // output [PD_NUM_WIDTH-1:0] dram_buffered_pd,
    output [SRAM_ADDR_WIDTH:0] free_sram_cells,
    output [SRAM_ADDR_WIDTH-1:0] sram_voq_len [0:PORT_NUM-1],
    output [VOQ_DEPTH_WIDTH-1:0] voq_len [0:PORT_NUM-1], // numbered as cells
    output [VOQ_DEPTH_WIDTH-1:0] dram_voq_len [0:PORT_NUM-1], // numbered as cells
    output voq_state [0:PORT_NUM-1],
    // credits manager
    input increase_cell_tx_fifo_credit,
    // stat
    output [$clog2(WBUFFER_CREDITS):0] wbuffer_usage,
    output [31:0] sram_usage,
    output [31:0] dram_usage,
    // start signal
    output reg running
);

    // admission control
    wire admission_grant_map [0:PORT_NUM-1];

    // credit
    wire increase_wbuffer_credit;

    // sram read
    wire sram_read_to_dram;
    wire sram_read_to_dram_rd;
    wire [PORT_WIDTH-1:0] sram_read_port;
    wire sram_dequeue_to_dram;

    // congestion manager
    wire pkt_drop;
    wire dram_dequeue;
    wire sram_dequeue;
    wire [PORT_WIDTH-1:0] sram_dequeue_port;
    wire free_dram_bucket;

    // start signal
    wire sram_packet_buffer_running;
    wire dram_packet_buffer_running;
    wire congestion_manager_running;

    // debug
    assign d_dram_write_en = dram_write_en;

    always @(posedge clk) begin
        if (~rst_n) begin
            running <= #TCQ 0;
        end
        else begin
            running <= #TCQ sram_packet_buffer_running & 
                dram_packet_buffer_running &
                congestion_manager_running;
        end
    end
    
    wire [CELL_DATA_WIDTH-1:0] cell_write;
    wire [PORT_WIDTH-1:0] cell_port;

    wire [RANK_WIDTH-1:0] step [0:PORT_NUM-1];
    wire [RANK_WIDTH-1:0] min_rank;
    wire [RANK_WIDTH-1:0] median_rank;
    wire [RANK_WIDTH-1:0] current_rank;

    buffer_location #(
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .SRAM_ADDR_WIDTH(SRAM_ADDR_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .PORT_WIDTH(PORT_WIDTH),
        .PORT_NUM(PORT_NUM),
        .TCQ(TCQ),
        .RANK_WIDTH(RANK_WIDTH),
        .WBUFFER_ADDR_WIDTH(WBUFFER_ADDR_WIDTH),
        .PD_CELL_NUM(PD_CELL_NUM),
        .VOQ_DEPTH_WIDTH(VOQ_DEPTH_WIDTH)
    ) buffer_location_i (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // pkt in
        .port_in(port_in),
        .cell_num_in(cell_num_in),
        .pkt_valid(pkt_valid),
        .next_pkt(next_pkt),
        .pkt_drop(pkt_drop),
        // cell in
        .cell_in(cell_in),
        .cell_valid_in(cell_valid_in),
        .cell_rd(cell_rd),
        // cell out
        .sram_write_en(sram_write_en),
        .sram_enqueue(sram_enqueue),
        // sram enqueue
        .sram_enqueue_port(sram_enqueue_port),
        .sram_enqueue_cell_num(sram_enqueue_cell_num),
        .sram_enqueue_start_buffer(sram_enqueue_start_buffer),
        .sram_write_addr(sram_write_addr),
        .dram_write_en(dram_write_en),
        .cell_write(cell_write),
        .cell_port(cell_port),
        // congestion manager
        .admission_grant_map(admission_grant_map),
        .voq_state(voq_state),
        .step(step),
        .min_rank(min_rank),
        .median_rank(median_rank),
        .current_rank(current_rank),
        .voq_len(voq_len),
        // wbuffer
        .wbuffer_usage(wbuffer_usage)
    );

    sram_packet_buffer #(
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .SRAM_ADDR_WIDTH(SRAM_ADDR_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .PORT_NUM(PORT_NUM),
        .PORT_WIDTH(PORT_WIDTH),
        .SRAM_READ_REQ_FIFO_DEPTH(SRAM_READ_REQ_FIFO_DEPTH),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .PD_CELL_NUM(PD_CELL_NUM),
        .PACKED_CELL_NUM(PACKED_CELL_NUM),
        .READ_DATA_FIFO_DEPTH(READ_DATA_FIFO_DEPTH),
        .WBUFFER_CREDITS(WBUFFER_CREDITS),
        .TCQ(TCQ)
    ) sram_packet_buffer_i (
        // debug
        .d_decrease_wbuffer_credit(d_decrease_wbuffer_credit),
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // pkt in
        .cell_in(cell_in),
        .cell_valid_in(cell_valid_in),
        .port_in(port_in),
        .cell_num_in(cell_num_in),
        .pkt_valid(pkt_valid),
        .cell_to_sram_port(cell_port),
        // congestion manager
        .admission_grant_map(admission_grant_map),
        // sram write req
        .sram_write_en(sram_write_en),
        .sram_write_addr(sram_write_addr),
        .sram_write_data(sram_write_data),
        // sram dequeue to port
        .sram_read_to_tx_in(sram_read_to_tx_in),
        .sram_dequeue_tx_port_in(sram_dequeue_tx_port_in),
        .sram_dequeue_tx_start_buffer_in(sram_dequeue_tx_start_buffer_in),
        .sram_dequeue_tx_prefetch_buffer_in(sram_dequeue_tx_prefetch_buffer_in),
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
        .sram_dequeue_out(sram_dequeue),
        .sram_dequeue_port_out(sram_dequeue_port),
        .sram_dequeue_to_dram_out(sram_dequeue_to_dram),
        // sram read data in
        .sram_read_data_valid_in(sram_read_data_valid_in),
        .sram_read_data_in(sram_read_data_in),
        // sram read data out
        .sram_read_to_tx_out(sram_read_to_tx_out),
        .sram_read_to_dram_out(sram_read_to_dram),
        .sram_read_data_out(sram_read_data_out),
        .sram_read_port_out(sram_read_port),
        .sram_read_meta_out(sram_read_meta_out),
        // credits
        .increase_wbuffer_credit(increase_wbuffer_credit),
        .increase_cell_tx_fifo_credit(increase_cell_tx_fifo_credit),
        .decrease_wbuffer_credit(dram_write_en),
        // stat
        .wbuffer_usage(wbuffer_usage),
        // start signal
        .running(sram_packet_buffer_running)
    );

    dram_packet_buffer #(
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .PORT_NUM(PORT_NUM),
        .PORT_WIDTH(PORT_WIDTH),
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .HBM_ADDR_WIDTH_PER_AXI_PORT(HBM_ADDR_WIDTH_PER_AXI_PORT),
        .WBUFFER_ADDR_WIDTH(WBUFFER_ADDR_WIDTH),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .DRAM_READ_REQ_FIFO_DEPTH(DRAM_READ_REQ_FIFO_DEPTH),
        .PACKED_CELL_NUM(PACKED_CELL_NUM),
        .TCQ(TCQ),
        .RANK_WIDTH(RANK_WIDTH)
    ) dram_packet_buffer_i (
        // debug
        .d_req_sched_valid(d_req_sched_valid),
        .d_req_sched_type(d_req_sched_type),
        .d_req_sched_rd(d_req_sched_rd),
        .d_req_checked_valid(d_req_checked_valid),
        .d_req_checked_type(d_req_checked_type),
        .d_req_checked_rd(d_req_checked_rd),
        .d_req_splitted_valid(d_req_splitted_valid),
        .d_req_splitted_type(d_req_splitted_type),
        .d_req_splitted_rd(d_req_splitted_rd),
        .d_req_out_valid(d_req_out_valid),
        .d_req_out_type(d_req_out_type),
        .d_req_out_rd(d_req_out_rd),

        .d_wbuffer_read_en(d_wbuffer_read_en),
        .d_wbuffer_read_rd(d_wbuffer_read_rd),
        .d_wbuffer_read_en_reg(d_wbuffer_read_en_reg),
        .d_increase_wbuffer_credit(d_increase_wbuffer_credit),

        .d_wr_req_cnt(d_wr_req_cnt),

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
        .d_wbuffer_read_meta_queue_len(d_wbuffer_read_meta_queue_len),
        .d_wbuffer_read_data_queue_len(d_wbuffer_read_data_queue_len),
        .d_dram_read_meta_queue_len(d_dram_read_meta_queue_len),
        .d_dram_read_data_queue_len(d_dram_read_data_queue_len),
        .d_wr_dram_addr(d_wr_dram_addr),
        .d_wbuffer_tag_read_en(d_wbuffer_tag_read_en),
        .d_wbuffer_tag_read_addr(d_wbuffer_tag_read_addr),
        .d_wr_dram_addr_reg(d_wr_dram_addr_reg),
        .d_wr_wbuffer_addr_reg(d_wr_wbuffer_addr_reg),
        .d_wr_valid_reg(d_wr_valid_reg),
        .d_wr_en(d_wr_en),
        .d_wbuffer_read_data_valid(d_wbuffer_read_data_valid),
        .d_wbuffer_read_data_rd(d_wbuffer_read_data_rd),
        .d_dram_read_data_valid(d_dram_read_data_valid),
        .d_dram_read_data_rd(d_dram_read_data_rd),
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // dram write
        .dram_write_en(dram_write_en),
        .cell_sram_to_dram(cell_write),
        .cell_sram_to_dram_port(cell_port),
        // dram enqueue
        .dram_enqueue(dram_enqueue),
        .dram_enqueue_port(dram_enqueue_port),
        .dram_enqueue_cell_num(dram_enqueue_cell_num),
        .dram_enqueue_bucket(dram_enqueue_bucket),
        .current_rank(current_rank),
        .dram_enqueue_wbuffer(dram_enqueue_wbuffer),
        // dram dequeue
        .dram_read_en(dram_read_en),
        .dram_dequeue_bucket(dram_dequeue_bucket),
        .dram_dequeue_port(dram_dequeue_port),
        .dram_dequeue_prefetch_buffer(dram_dequeue_prefetch_buffer),
        .dram_dequeue_wbuffer(dram_dequeue_wbuffer),
        .dram_dequeue(dram_dequeue),
        // dram read data out
        .dram_read_data_out(dram_read_data_out),
        .read_meta_out(dram_read_meta_out),
        .dram_read_to_tx(dram_read_to_tx),
        .dram_read_to_tx_rd(dram_read_to_tx_rd_out),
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
        // credits
        .increase_wbuffer_credit(increase_wbuffer_credit),
        // start signal
        .running(dram_packet_buffer_running),
        .min_rank(min_rank),
        .median_rank(median_rank)
    );

    congestion_manager #(
        .PORT_NUM(PORT_NUM),
        .PORT_WIDTH(PORT_WIDTH),
        .SRAM_ADDR_WIDTH(SRAM_ADDR_WIDTH),
        .PD_NUM_WIDTH(PD_NUM_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .VOQ_DEPTH_WIDTH(VOQ_DEPTH_WIDTH),
        .PACKED_PD_NUM(PACKED_PD_NUM),
        .PD_CELL_NUM(PD_CELL_NUM),
        .PACKED_CELL_NUM(PACKED_CELL_NUM),
        .STOP_EVICT_TH(STOP_EVICT_TH),
        .AQM_DROP_TH(AQM_DROP_TH),
        .TCQ(TCQ)
    ) congestion_manager_i (
        // debug
        .d_drop_th(d_drop_th),
        .d_evict_th(d_evict_th),
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // pkt num
        .total_pkt(total_pkt),
        .accepted_pkt(accepted_pkt),
        .dropped_pkt(dropped_pkt),
        .total_dropped_pkt(total_dropped_pkt),
        // .sram_buffered_pkt(sram_buffered_pd),
        // .dram_buffered_pkt(dram_buffered_pd),
        .sram_usage(sram_usage),
        .dram_usage(dram_usage),
        // cell num
        .free_sram_cells(free_sram_cells),
        // voq info
        .sram_voq_len(sram_voq_len),
        .voq_len(voq_len),
        .dram_voq_len(dram_voq_len),
        .voq_state(voq_state),
        // admission control
        .admission_request(pkt_valid && next_pkt),
        .admission_cell_num(cell_num_in),
        .admission_port(port_in),
        .admission_grant_map(admission_grant_map),
        // sram enqueue
        .sram_enqueue(sram_enqueue), // enqueue pd
        .sram_write_en(sram_write_en), // write cell
        .sram_enqueue_port(sram_enqueue_port), // cell write port
        // sram dequeue
        .sram_dequeue(sram_dequeue),
        .sram_read_en(sram_read_en),
        .sram_dequeue_port(sram_dequeue_port),
        .sram_dequeue_to_dram(sram_dequeue_to_dram),
        // dram enqueue
        .dram_enqueue(dram_enqueue),
        .dram_write_en(dram_write_en),
        .dram_enqueue_port(cell_port),
        // dram dequeue
        .dram_dequeue(dram_dequeue),
        .dram_read_en(dram_read_en),
        .dram_dequeue_port(dram_dequeue_port),
        // pd drop
        .pkt_drop(pkt_drop),
        // current rank
        .step(step),
        // start signal
        .running(congestion_manager_running)
    );

endmodule
