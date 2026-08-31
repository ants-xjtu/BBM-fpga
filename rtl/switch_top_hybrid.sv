`timescale 1ns / 1ps

module switch_top_hybrid #(
    parameter PD_WIDTH = 32,
    parameter CELL_DATA_WIDTH = 4096,
    parameter SRAM_ADDR_WIDTH = 12,
    parameter CELL_NUM_WIDTH = 5,
    parameter PORT_NUM = 8,
    parameter PORT_WIDTH = 3,
    parameter PD_NUM_WIDTH = 32,
    parameter DRAM_BUCKET_ADDR_WIDTH = 14,
    parameter WBUFFER_ADDR_WIDTH = 8,
    parameter HBM_ADDR_WIDTH_PER_AXI_PORT = 23,
    parameter PREFETCH_ADDR_WIDTH = 9,
    parameter SRAM_READ_REQ_FIFO_DEPTH = 512,
    parameter DRAM_READ_REQ_FIFO_DEPTH = 512,
    parameter DRAM_VOQ_FIFO_DEPTH = 1 << 11,
    parameter SRAM_VOQ_FIFO_DEPTH = 1 << 10,
    parameter PORT_TX_FIFO_DEPTH = 32,
    parameter READ_DATA_FIFO_DEPTH = 64,
    parameter PACKED_PD_NUM = 4,
    parameter PD_CELL_NUM = 4,
    parameter PACKED_CELL_NUM = 16,
    parameter VOQ_DEPTH_WIDTH = 15,
    parameter MAX_DRAM_VOQ_DEPTH = 1 << 11,
    parameter AQM_DROP_TH = 1 << 13, // 8k pkts
    parameter AXI_PORT_NUM = 8,
    parameter AXI_PORT_WIDTH = 4,
    parameter MAX_AXI_PORT_NUM = 16,
    parameter STACK_WIDTH = 1,
    parameter TXN_DATA_WIDTH = 4096,
    parameter BURST_SIZE = 5,
    parameter BURST_LENGTH = 4,
    parameter HBM_DATA_WIDTH = 256,
    parameter WBUFFER_CREDITS = 256,
    parameter PORT_BUFFER_CREDITS = 64,
    parameter string PORT_RATE = "100G",
    parameter integer ROUTE_SRAM_QUOTA = 1,
    parameter integer ROUTE_DRAM_QUOTA = 1
) (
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

    output d_hbm_running,
    output d_apb_complete,
    output d_dlb_running,
    output d_tm_running,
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
    output [31:0] d_dram_read_req_cnt,
    output [31:0] d_dram_read_data_cnt,
    output [PREFETCH_ADDR_WIDTH-1:0] d_prefetch_addr_req,
    output [PREFETCH_ADDR_WIDTH-1:0] d_prefetch_addr_return,
    output [$clog2(SRAM_VOQ_FIFO_DEPTH)-1:0] d_sram_voq_depth [0:PORT_NUM-1],
    output [$clog2(DRAM_VOQ_FIFO_DEPTH)-1:0] d_dram_voq_depth [0:PORT_NUM-1],
    output [PORT_WIDTH-1:0] d_dram_enqueue_port,
    output [PORT_WIDTH-1:0] d_dram_dequeue_port,
    output [DRAM_BUCKET_ADDR_WIDTH-1:0] d_wr_dram_addr,
    output d_wbuffer_tag_read_en,
    output [WBUFFER_ADDR_WIDTH-1:0] d_wbuffer_tag_read_addr,
    output [DRAM_BUCKET_ADDR_WIDTH-1:0] d_wr_dram_addr_reg,
    output [WBUFFER_ADDR_WIDTH-1:0] d_wr_wbuffer_addr_reg,
    output d_wr_valid_reg,
    output d_wr_en,
    output d_dram_write_en,
    output d_dram_read_en,
    output d_wbuffer_read_data_valid,
    output d_wbuffer_read_data_rd,
    output d_dram_read_data_valid,
    output d_dram_read_data_rd,
    // clock and reset
    input HBM_REF_CLK_0,
    input APB_0_PCLK,
    input APB_0_PRESET_N,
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
    // congestion manager
    output [PD_NUM_WIDTH-1:0] total_pkt,
    output [PD_NUM_WIDTH-1:0] accepted_pkt,
    output [PD_NUM_WIDTH-1:0] dropped_pkt [0:PORT_NUM-1],
    output [PD_NUM_WIDTH-1:0] total_dropped_pkt,
    // output [PD_NUM_WIDTH-1:0] sram_buffered_pd,
    // output [PD_NUM_WIDTH-1:0] dram_buffered_pd,
    output [SRAM_ADDR_WIDTH:0] free_sram_cells,
    output [SRAM_ADDR_WIDTH-1:0] sram_voq_len [0:PORT_NUM-1],
    output [VOQ_DEPTH_WIDTH-1:0] voq_len [0:PORT_NUM-1],
    output [VOQ_DEPTH_WIDTH-1:0] dram_voq_len [0:PORT_NUM-1],
    output voq_state [0:PORT_NUM-1],
    // stat
    output [$clog2(WBUFFER_CREDITS):0] wbuffer_usage,
    output [31:0] sram_usage,
    output [31:0] dram_usage,
    // dram temp
    output DRAM_0_STAT_CATTRIP,
    output [6:0] DRAM_0_STAT_TEMP,
    // start signal
    output reg running, // need reset

    // for debugging
    input start_traffic,
    output [31:0] turn,
    output dram_req_valid_out, // req valid in
    output dram_req_rd_out, // req rdy in
    output dram_write_data_valid_out, // wdata valid in
    output dram_write_data_rd_out, // wdata rdy in
    output sram_write_en_out,
    output sram_read_en_out,

    output wdata_valid [0:AXI_PORT_NUM-1],
    output wdata_rdy [0:AXI_PORT_NUM-1],
    output req_valid [0:AXI_PORT_NUM-1],
    output req_rdy [0:AXI_PORT_NUM-1],
    output axi_awvalid [0:MAX_AXI_PORT_NUM-1],
    output axi_awready [0:MAX_AXI_PORT_NUM-1],
    output axi_wvalid [0:MAX_AXI_PORT_NUM-1],
    output axi_wready [0:MAX_AXI_PORT_NUM-1],
    output axi_arvalid [0:MAX_AXI_PORT_NUM-1],
    output axi_arready [0:MAX_AXI_PORT_NUM-1],

    output [31:0] total_read_bytes,
    output [31:0] total_write_bytes
    );

    localparam REQ_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + 1;

    reg rst_tm_r1_n;
    reg rst_tm_r2_n;

    reg rst_sram_r1_n;
    reg rst_sram_r2_n;

    reg rst_hbm_r1_n;
    reg rst_hbm_r2_n;

    reg rst_hb_r1_n;
    reg rst_hb_r2_n;

    always @(posedge clk) begin
        rst_tm_r1_n <= rst_n;
        rst_tm_r2_n <= rst_tm_r1_n;
    end

    always @(posedge clk) begin
        rst_sram_r1_n <= rst_n;
        rst_sram_r2_n <= rst_sram_r1_n;
    end

    always @(posedge clk) begin
        rst_hbm_r1_n <= rst_n;
        rst_hbm_r2_n <= rst_hbm_r1_n;
    end

    always @(posedge clk) begin
        rst_hb_r1_n <= rst_n;
        rst_hb_r2_n <= rst_hb_r1_n;
    end

    // dram req
    wire dram_req_valid_in;
    wire [REQ_WIDTH-1:0] dram_req_in;
    wire dram_req_rd_in;
    wire [REQ_WIDTH-1:0] dram_req_out;
    // dram write data
    wire dram_write_data_valid_in;
    wire [CELL_DATA_WIDTH-1:0] dram_write_data_in;
    wire dram_write_data_rd_in;
    wire [CELL_DATA_WIDTH-1:0] dram_write_data_out;
    // dram read data
    wire [CELL_DATA_WIDTH-1:0] dram_read_data_in;
    wire dram_read_data_valid_in;
    wire dram_read_data_rd_in;
    wire [CELL_DATA_WIDTH-1:0] dram_read_data_out;
    wire dram_read_data_valid_out;
    wire dram_read_data_rd_out;

    // sram write req
    wire sram_write_en_in;
    wire [SRAM_ADDR_WIDTH-1:0] sram_write_addr_in;
    wire [CELL_DATA_WIDTH-1:0] sram_write_data_in;
    // wire sram_write_en_out;
    wire [SRAM_ADDR_WIDTH-1:0] sram_write_addr_out;
    wire [CELL_DATA_WIDTH-1:0] sram_write_data_out;
    // sram read req
    wire sram_read_en_in;
    wire [SRAM_ADDR_WIDTH-1:0] sram_read_addr_in;
    // wire sram_read_en_out;
    wire [SRAM_ADDR_WIDTH-1:0] sram_read_addr_out;
    // sram read data
    wire sram_read_data_valid_in;
    wire [CELL_DATA_WIDTH-1:0] sram_read_data_in;
    wire sram_read_data_valid_out;
    wire [CELL_DATA_WIDTH-1:0] sram_read_data_out;

    // start signal
    wire traffic_manager_running;
    wire hbm_manager_running;
    wire sram_manager_running;
    wire hb_infc_running;

    always @(posedge clk) begin
        if (~rst_n) begin
            running <= 0;
        end
        else begin
            running <= traffic_manager_running & 
                        hbm_manager_running &
                        sram_manager_running &
                        hb_infc_running;
        end
    end

    // debug
    assign d_tm_running = traffic_manager_running;
    assign d_hbm_running = hbm_manager_running;

    traffic_manager #(
        .PD_WIDTH(PD_WIDTH),
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .SRAM_ADDR_WIDTH(SRAM_ADDR_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .PORT_NUM(PORT_NUM),
        .PORT_WIDTH(PORT_WIDTH),
        .PD_NUM_WIDTH(PD_NUM_WIDTH),
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .HBM_ADDR_WIDTH_PER_AXI_PORT(HBM_ADDR_WIDTH_PER_AXI_PORT),
        .WBUFFER_ADDR_WIDTH(WBUFFER_ADDR_WIDTH),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .SRAM_READ_REQ_FIFO_DEPTH(SRAM_READ_REQ_FIFO_DEPTH),
        .DRAM_READ_REQ_FIFO_DEPTH(DRAM_READ_REQ_FIFO_DEPTH),
        .DRAM_VOQ_FIFO_DEPTH(DRAM_VOQ_FIFO_DEPTH),
        .SRAM_VOQ_FIFO_DEPTH(SRAM_VOQ_FIFO_DEPTH),
        .PORT_TX_FIFO_DEPTH(PORT_TX_FIFO_DEPTH),
        .READ_DATA_FIFO_DEPTH(READ_DATA_FIFO_DEPTH),
        .PACKED_PD_NUM(PACKED_PD_NUM),
        .PD_CELL_NUM(PD_CELL_NUM),
        .PACKED_CELL_NUM(PACKED_CELL_NUM),
        .VOQ_DEPTH_WIDTH(VOQ_DEPTH_WIDTH),
        .MAX_DRAM_VOQ_DEPTH(MAX_DRAM_VOQ_DEPTH),
        .AQM_DROP_TH(AQM_DROP_TH),
        .PORT_RATE(PORT_RATE),
        .WBUFFER_CREDITS(WBUFFER_CREDITS),
        .PORT_BUFFER_CREDITS(PORT_BUFFER_CREDITS),
        .ROUTE_SRAM_QUOTA(ROUTE_SRAM_QUOTA),
        .ROUTE_DRAM_QUOTA(ROUTE_DRAM_QUOTA),
        .TCQ(1)
    ) traffic_manager_i (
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
        .d_decrease_wbuffer_credit(d_decrease_wbuffer_credit),

        .d_wr_req_cnt(d_wr_req_cnt),

        .d_bm_running(d_bm_running),
        .d_qm_running(d_qm_running),
        .d_s2d_running(d_s2d_running),
        .d_pb_running(d_pb_running),
        .d_cell_prefetch_write_en(d_cell_prefetch_write_en),
        .d_cell_prefetch_write_addr(d_cell_prefetch_write_addr),
        .d_cell_prefetch_read_en(d_cell_prefetch_read_en),
        .d_cell_prefetch_read_addr(d_cell_prefetch_read_addr),
        .d_cell_rdy_map(d_cell_rdy_map),
        .d_update_map(d_update_map),
        // .d_req_checked_valid(d_req_checked_valid),
        // .d_req_checked_type(d_req_checked_type),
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
        .d_dram_read_req_cnt(d_dram_read_req_cnt),
        .d_dram_read_data_cnt(d_dram_read_data_cnt),
        .d_prefetch_addr_req(d_prefetch_addr_req),
        .d_prefetch_addr_return(d_prefetch_addr_return),
        .d_sram_voq_depth(d_sram_voq_depth),
        .d_dram_voq_depth(d_dram_voq_depth),
        .d_dram_enqueue_port(d_dram_enqueue_port),
        .d_dram_dequeue_port(d_dram_dequeue_port),
        .d_wr_dram_addr(d_wr_dram_addr),
        .d_wbuffer_tag_read_en(d_wbuffer_tag_read_en),
        .d_wbuffer_tag_read_addr(d_wbuffer_tag_read_addr),
        .d_wr_dram_addr_reg(d_wr_dram_addr_reg),
        .d_wr_wbuffer_addr_reg(d_wr_wbuffer_addr_reg),
        .d_wr_valid_reg(d_wr_valid_reg),
        .d_wr_en(d_wr_en),
        .d_dram_read_en(d_dram_read_en),
        .d_dram_write_en(d_dram_write_en),
        .d_wbuffer_read_data_valid(d_wbuffer_read_data_valid),
        .d_wbuffer_read_data_rd(d_wbuffer_read_data_rd),
        .d_dram_read_data_valid(d_dram_read_data_valid),
        .d_dram_read_data_rd(d_dram_read_data_rd),
        // clock and reset
        .clk(clk),
        .rst_n(rst_tm_r2_n),
        // pkt in
        .cell_in(cell_in),
        .cell_valid_in(cell_valid_in),
        .cell_rd(cell_rd),
        .port_in(port_in),
        .cell_num_in(cell_num_in),
        .pkt_valid(pkt_valid),
        .next_pkt(next_pkt),
        // pkt out
        .pd_tx(pd_tx),
        .port_tx(port_tx),
        .cell_tx(cell_tx),
        // interface of dram
        .wdata_out(dram_write_data_in),
        .wdata_valid_out(dram_write_data_valid_in),
        .wdata_rd_out(dram_write_data_rd_in),
        .req_out(dram_req_in),
        .req_valid_out(dram_req_valid_in),
        .req_rd_out(dram_req_rd_in),
        .rdata_in(dram_read_data_out),
        .rdata_valid_in(dram_read_data_valid_out),
        .rdata_rd_in(dram_read_data_rd_out),
        // sram write req
        .sram_write_en(sram_write_en_in),
        .sram_write_addr(sram_write_addr_in),
        .sram_write_data(sram_write_data_in),
        // sram read req
        .sram_read_en(sram_read_en_in),
        .sram_read_addr(sram_read_addr_in),
        // sram read data
        .sram_read_data_valid_in(sram_read_data_valid_out),
        .sram_read_data_in(sram_read_data_out),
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
        // stat
        .wbuffer_usage(wbuffer_usage),
        .sram_usage(sram_usage),
        .dram_usage(dram_usage),
        // start signal
        .running(traffic_manager_running),

        .start_traffic(start_traffic),

        .turn(turn)
    );

    hybrid_buffer_interface #(
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .SRAM_ADDR_WIDTH(SRAM_ADDR_WIDTH),
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .HBM_ADDR_WIDTH_PER_AXI_PORT(HBM_ADDR_WIDTH_PER_AXI_PORT),
        .TCQ(1)
    ) hybrid_buffer_interfac_i (
        // clock and reset
        .clk(clk),
        .rst_n(rst_hb_r2_n),
        // sram write req
        .sram_write_en_in(sram_write_en_in),
        .sram_write_addr_in(sram_write_addr_in),
        .sram_write_data_in(sram_write_data_in),
        .sram_write_en_out(sram_write_en_out),
        .sram_write_addr_out(sram_write_addr_out),
        .sram_write_data_out(sram_write_data_out),
        // sram read req
        .sram_read_en_in(sram_read_en_in),
        .sram_read_addr_in(sram_read_addr_in),
        .sram_read_en_out(sram_read_en_out),
        .sram_read_addr_out(sram_read_addr_out),
        // sram read data
        .sram_read_data_in(sram_read_data_in),
        .sram_read_data_valid_in(sram_read_data_valid_in),
        .sram_read_data_out(sram_read_data_out),
        .sram_read_data_valid_out(sram_read_data_valid_out),
        // dram req
        .dram_req_valid_in(dram_req_valid_in),
        .dram_req_in(dram_req_in),
        .dram_req_rd_in(dram_req_rd_in),
        .dram_req_valid_out(dram_req_valid_out),
        .dram_req_out(dram_req_out),
        .dram_req_rd_out(dram_req_rd_out),
        // dram write data
        .dram_write_data_valid_in(dram_write_data_valid_in),
        .dram_write_data_in(dram_write_data_in),
        .dram_write_data_rd_in(dram_write_data_rd_in),
        .dram_write_data_valid_out(dram_write_data_valid_out),
        .dram_write_data_out(dram_write_data_out),
        .dram_write_data_rd_out(dram_write_data_rd_out),
        // dram read data
        .dram_read_data_in(dram_read_data_in),
        .dram_read_data_valid_in(dram_read_data_valid_in),
        .dram_read_data_rd_in(dram_read_data_rd_in),
        .dram_read_data_out(dram_read_data_out),
        .dram_read_data_valid_out(dram_read_data_valid_out),
        .dram_read_data_rd_out(dram_read_data_rd_out),
        // start signal
        .running(hb_infc_running)
    );

    sram_manager #(
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .SRAM_ADDR_WIDTH(SRAM_ADDR_WIDTH),
        .TCQ(1)
    ) sram_manager_i (
        // clock and reset
        .clk(clk),
        .rst_n(rst_sram_r2_n),
        // sram write req
        .sram_write_en(sram_write_en_out),
        .sram_write_data(sram_write_data_out),
        .sram_write_addr(sram_write_addr_out),
        // sram read req
        .sram_read_en(sram_read_en_out),
        .sram_read_addr(sram_read_addr_out),
        // sram read data
        .sram_read_data(sram_read_data_in),
        .sram_read_data_valid(sram_read_data_valid_in),
        // start signal
        .running(sram_manager_running)
    );

    hbm_manager #(
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .TXN_DATA_WIDTH(TXN_DATA_WIDTH),
        .HBM_DATA_WIDTH(HBM_DATA_WIDTH),
        .HBM_ADDR_WIDTH_PER_AXI_PORT(HBM_ADDR_WIDTH_PER_AXI_PORT),
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .BURST_SIZE(BURST_SIZE),
        .BURST_LENGTH(BURST_LENGTH),
        .AXI_PORT_NUM(AXI_PORT_NUM),
        .MAX_AXI_PORT_NUM(MAX_AXI_PORT_NUM),
        .AXI_PORT_WIDTH(AXI_PORT_WIDTH),
        .STACK_WIDTH(STACK_WIDTH),
        .TCQ(1)
    ) hbm_manager_i (
        // debug
        .d_apb_complete(d_apb_complete),
        .d_dlb_running(d_dlb_running),
        // clock and reset
        .HBM_REF_CLK_0(HBM_REF_CLK_0),
        .APB_0_PCLK(APB_0_PCLK),
        .clk(clk),
        .rst_n(rst_hbm_r2_n),
        .APB_0_PRESET_N(APB_0_PRESET_N),
        // port signal
        .req_in(dram_req_out),
        .req_valid_in(dram_req_valid_out),
        .req_rdy_in(dram_req_rd_out),
        .wdata_in(dram_write_data_out),
        .wdata_valid_in(dram_write_data_valid_out),
        .wdata_rdy_in(dram_write_data_rd_out),
        .rdata_out(dram_read_data_in),
        .rdata_valid_out(dram_read_data_valid_in),
        .rdata_rdy_out(dram_read_data_rd_in),
        // temp
        .DRAM_0_STAT_CATTRIP(DRAM_0_STAT_CATTRIP),
        .DRAM_0_STAT_TEMP(DRAM_0_STAT_TEMP),
        // start signal
        .running(hbm_manager_running),

        .wdata_valid(wdata_valid),
        .wdata_rdy(wdata_rdy),
        .req_valid(req_valid),
        .req_rdy(req_rdy),
        .axi_awvalid(axi_awvalid),
        .axi_awready(axi_awready),
        .axi_wvalid(axi_wvalid),
        .axi_wready(axi_wready),
        .axi_arvalid(axi_arvalid),
        .axi_arready(axi_arready),

        .total_read_bytes(total_read_bytes),
        .total_write_bytes(total_write_bytes)
    );

endmodule
