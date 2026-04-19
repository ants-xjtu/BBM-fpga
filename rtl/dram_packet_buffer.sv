`timescale 1ns / 1ps

module dram_packet_buffer #(
    parameter CELL_DATA_WIDTH = 4096,
    parameter CELL_NUM_WIDTH = 5,
    parameter PORT_NUM = 8,
    parameter PORT_WIDTH = 3,
    parameter DRAM_BUCKET_ADDR_WIDTH = 14,
    parameter HBM_ADDR_WIDTH_PER_AXI_PORT = 23,
    parameter WBUFFER_ADDR_WIDTH = 8,
    parameter PREFETCH_ADDR_WIDTH = 9,
    parameter DRAM_READ_REQ_FIFO_DEPTH = 512,
    parameter PACKED_CELL_NUM = 16,
    localparam REQ_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + 1,
    localparam SRAM_READ_META_WIDTH = PREFETCH_ADDR_WIDTH,
    localparam DRAM_READ_META_WIDTH = PREFETCH_ADDR_WIDTH + DRAM_BUCKET_ADDR_WIDTH + $clog2(PACKED_CELL_NUM),
    parameter TCQ = 1,
    parameter RANK_WIDTH = 16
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
    output [15:0] d_wr_req_cnt,

    output d_free_dram_bucket,
    output [WBUFFER_ADDR_WIDTH-1:0] d_next_wbuffer_addr,
    output d_wbuffer_hit,
    // output d_req_checked_valid,
    // output d_req_checked_type,
    output [DRAM_BUCKET_ADDR_WIDTH-1:0] d_tag_lhs,
    output d_tag_lhs_valid,
    output [DRAM_BUCKET_ADDR_WIDTH-1:0] d_tag_rhs,
    output d_tag_rhs_valid,
    output [WBUFFER_ADDR_WIDTH-1:0] d_sched_wbuffer_addr,
    output [WBUFFER_ADDR_WIDTH-1:0] d_wr_wbuffer_addr,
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
    output d_wbuffer_read_data_valid,
    output d_wbuffer_read_data_rd,
    output d_dram_read_data_valid,
    output d_dram_read_data_rd,
    // clock and reset
    input clk,
    input rst_n,
    // dram write
    input dram_write_en,
    input [CELL_DATA_WIDTH-1:0] cell_sram_to_dram,
    input [PORT_WIDTH-1:0] cell_sram_to_dram_port,
    // dram enqueue
    output dram_enqueue,
    output [PORT_WIDTH-1:0] dram_enqueue_port,
    output [CELL_NUM_WIDTH-1:0] dram_enqueue_cell_num,
    output [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_enqueue_bucket,
    input [RANK_WIDTH-1:0] current_rank,
    output [WBUFFER_ADDR_WIDTH-1:0] dram_enqueue_wbuffer,
    // dram dequeue
    input dram_read_en,
    input [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_dequeue_bucket,
    input [PORT_WIDTH-1:0] dram_dequeue_port,
    input [PREFETCH_ADDR_WIDTH-1:0] dram_dequeue_prefetch_buffer,
    input [WBUFFER_ADDR_WIDTH-1:0] dram_dequeue_wbuffer,
    output dram_dequeue,
    // dram read data out
    output [CELL_DATA_WIDTH-1:0] dram_read_data_out,
    output [SRAM_READ_META_WIDTH-1:0] read_meta_out,
    output dram_read_to_tx,
    input dram_read_to_tx_rd,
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
    // credits
    output increase_wbuffer_credit,
    // start signal
    output reg running,
    output [RANK_WIDTH-1:0] median_rank,
    output [RANK_WIDTH-1:0] min_rank
);

    // dram bucket
    wire [DRAM_BUCKET_ADDR_WIDTH-1:0] next_dram_bucket_addr;
    wire [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_bucket_addr_returned;
    wire alloc_dram_bucket;
    wire free_dram_bucket;

    wire [PORT_WIDTH-1:0] dram_dequeue_port_out;
    wire [WBUFFER_ADDR_WIDTH-1:0] dram_dequeue_wbuffer_out;
    wire [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_dequeue_bucket_out;

    // wdata and wreq
    wire [CELL_DATA_WIDTH-1:0] cell_write_to_dram;
    wire cell_write_en;
    wire [WBUFFER_ADDR_WIDTH-1:0] cell_write_wbuffer_addr;

    // wbuffer
    wire [WBUFFER_ADDR_WIDTH-1:0] next_wbuffer_addr;
    wire alloc_wbuffer;

    // rdata and rreq
    wire [PREFETCH_ADDR_WIDTH*PACKED_CELL_NUM-1:0] batch_prefetch_addr;
    wire [PREFETCH_ADDR_WIDTH*PACKED_CELL_NUM-1:0] batch_prefetch_addr_out;

    wire [CELL_DATA_WIDTH-1:0] cell_read_to_tx;
    wire [DRAM_READ_META_WIDTH-1:0] cell_read_meta;
    wire [DRAM_BUCKET_ADDR_WIDTH-1:0] cell_read_bucket_addr;
    wire [$clog2(PACKED_CELL_NUM)-1:0] cell_read_cnt;
    wire cell_read_data_valid;
    wire cell_read_data_rd;

    // rdata out
    reg [CELL_DATA_WIDTH-1:0] cell_read_data_out_r1;
    reg cell_read_data_out_valid_r1;
    reg [CELL_DATA_WIDTH-1:0] cell_read_data_out_r2;
    reg cell_read_data_out_valid_r2;
    reg [$clog2(PACKED_CELL_NUM)-1:0] cell_read_cnt_r1;
    reg [$clog2(PACKED_CELL_NUM)-1:0] cell_read_cnt_r2;
    reg [PREFETCH_ADDR_WIDTH*PACKED_CELL_NUM-1:0] batch_prefetch_addr_out_reg;

    // start signal
    wire dram_enqueue_running;
    wire dram_dequeue_running;
    wire dram_control_running;
    wire dram_bucket_list_running;
    wire dram_bucket_ref_cnt_running;
    wire dram_bucket_meta_running;

    // debug
    assign d_free_dram_bucket = free_dram_bucket;
    assign d_next_dram_bucket_addr = next_dram_bucket_addr;

    always @(posedge clk) begin
        if (~rst_n) begin
            running <= #TCQ 0;
        end
        else begin
            running <= #TCQ dram_enqueue_running &
                dram_dequeue_running &
                dram_control_running &
                dram_bucket_list_running;
        end
    end

    wire [RANK_WIDTH-1:0] next_rank;

    dram_enqueue #(
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .PORT_WIDTH(PORT_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .WBUFFER_ADDR_WIDTH(WBUFFER_ADDR_WIDTH),
        .PACKED_CELL_NUM(PACKED_CELL_NUM),
        .TCQ(TCQ),
        .RANK_WIDTH(RANK_WIDTH)
    ) dram_enqueue_i (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // cell in
        .dram_write_en(dram_write_en),
        .cell_sram_to_dram(cell_sram_to_dram),
        .cell_sram_to_dram_port(cell_sram_to_dram_port),
        // dram bucket buffer alloc
        .next_dram_bucket_addr(next_dram_bucket_addr),
        .alloc_dram_bucket(alloc_dram_bucket),
        // wbuffer alloc
        .next_wbuffer_addr(next_wbuffer_addr),
        .alloc_wbuffer(alloc_wbuffer),
        // data to wbuffer
        .cell_write_to_dram(cell_write_to_dram),
        .cell_write_en(cell_write_en),
        .cell_write_wbuffer_addr(cell_write_wbuffer_addr),
        // dram enqueue
        .dram_enqueue(dram_enqueue),
        .dram_enqueue_port(dram_enqueue_port),
        .dram_enqueue_cell_num(dram_enqueue_cell_num),
        .dram_enqueue_bucket(dram_enqueue_bucket),
        .dram_enqueue_wbuffer(dram_enqueue_wbuffer),
        // start signal
        .running(dram_enqueue_running),
        .current_rank(current_rank),
        .next_rank(next_rank)
    );

    dram_dequeue #(
        .PORT_WIDTH(PORT_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .PACKED_CELL_NUM(PACKED_CELL_NUM),
        .WBUFFER_ADDR_WIDTH(WBUFFER_ADDR_WIDTH),
        .TCQ(TCQ)
    ) dram_dequeue_i (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // dram dequeue
        .dram_read_en(dram_read_en),
        .dram_dequeue_port(dram_dequeue_port),
        .dram_dequeue_bucket(dram_dequeue_bucket),
        .dram_dequeue_prefetch_buffer(dram_dequeue_prefetch_buffer),
        .dram_dequeue_wbuffer(dram_dequeue_wbuffer),
        // dram read req
        .dram_dequeue(dram_dequeue),
        .dram_dequeue_port_out(dram_dequeue_port_out),
        .dram_dequeue_wbuffer_out(dram_dequeue_wbuffer_out),
        .dram_dequeue_bucket_out(dram_dequeue_bucket_out),
        .batch_prefetch_addr(batch_prefetch_addr),
        // start signal
        .running(dram_dequeue_running)
    );

    dram_bucket_list #(
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .TCQ(TCQ)
    ) dram_bucket_list_i (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // alloc port
        .alloc_en(alloc_dram_bucket),
        .next_dram_bucket_addr(next_dram_bucket_addr),
        // free port
        .free_en(free_dram_bucket),
        .dram_bucket_addr_returned(dram_bucket_addr_returned),
        // start signal
        .running(dram_bucket_list_running)
    );

    // wire ref_cnt_update_en;
    // assign ref_cnt_update_en = cell_read_data_valid & cell_read_data_rd;
    // wire [DRAM_BUCKET_ADDR_WIDTH-1:0] ref_cnt_update_addr;
    // assign ref_cnt_update_addr = cell_read_bucket_addr;

    // dram_bucket_ref_cnt #(
    //     .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
    //     .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
    //     .PACKED_CELL_NUM(PACKED_CELL_NUM),
    //     .TCQ(TCQ)
    // ) dram_bucket_ref_cnt_i (
    //     // clock and rst_n
    //     .clk(clk),
    //     .rst_n(rst_n),
    //     // update ref cnt
    //     .ref_cnt_update_en(ref_cnt_update_en),
    //     .ref_cnt_update_addr(ref_cnt_update_addr),
    //     // free en
    //     .free_dram_bucket(free_dram_bucket),
    //     .dram_bucket_addr_returned(dram_bucket_addr_returned),
    //     // start signal
    //     .running(dram_bucket_ref_cnt_running)
    // );

    assign free_dram_bucket = cell_read_data_valid & cell_read_data_rd & (cell_read_cnt == PACKED_CELL_NUM - 1);
    assign dram_bucket_addr_returned = cell_read_bucket_addr;

    // dram_bucket_meta #(
    //     .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
    //     .BATCH_SIZE(PACKED_CELL_NUM),
    //     .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
    //     .TCQ(TCQ)
    // ) dram_bucket_meta_i (
    //     // clock and reset
    //     .clk(clk),
    //     .rst_n(rst_n),
    //     // meta in
    //     .dram_meta_in(batch_prefetch_addr),
    //     .dram_bucket_addr_wr(dram_dequeue_bucket_out),
    //     .dram_meta_wr_en(dram_dequeue),
    //     // meta out
    //     .dram_meta_out(batch_prefetch_addr_out),
    //     .dram_meta_rd_en(cell_read_data_valid & cell_read_data_rd),
    //     .dram_bucket_addr_rd(cell_read_bucket_addr),
    //     // start
    //     .running(dram_bucket_meta_running)
    // );

    assign dram_read_to_tx = cell_read_data_valid;
    assign dram_read_data_out = cell_read_to_tx;
    assign cell_read_data_rd = dram_read_to_tx_rd;
    assign {read_meta_out, cell_read_bucket_addr, cell_read_cnt} = cell_read_meta;

    // always @(posedge clk) begin
    //     if (~rst_n) begin
    //         cell_read_data_out_valid_r1 <= #TCQ 0;
    //         cell_read_data_out_valid_r2 <= #TCQ 0;
    //     end
    //     else begin
    //         if (cell_read_data_rd) begin
    //             if (cell_read_data_valid) begin
    //                 cell_read_data_out_valid_r1 <= #TCQ 1;
    //                 cell_read_data_out_r1 <= #TCQ cell_read_to_tx;
    //                 cell_read_cnt_r1 <= #TCQ cell_read_cnt;
    //             end
    //             else begin
    //                 cell_read_data_out_valid_r1 <= #TCQ 0;
    //             end
    //         end

    //         if (cell_read_data_rd) begin
    //             if (cell_read_data_out_valid_r1) begin
    //                 cell_read_data_out_valid_r2 <= #TCQ 1;
    //                 cell_read_data_out_r2 <= #TCQ cell_read_data_out_r1;
    //                 batch_prefetch_addr_out_reg <= #TCQ batch_prefetch_addr_out;
    //                 cell_read_cnt_r2 <= #TCQ cell_read_cnt_r1;
    //             end
    //             else begin
    //                 cell_read_data_out_valid_r2 <= #TCQ 0;
    //             end
    //         end
    //     end
    // end

    dram_control_unit #(
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .WBUFFER_ADDR_WIDTH(WBUFFER_ADDR_WIDTH),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .HBM_ADDR_WIDTH_PER_AXI_PORT(HBM_ADDR_WIDTH_PER_AXI_PORT),
        .BATCH_SIZE(PACKED_CELL_NUM),
        .DRAM_READ_REQ_FIFO_DEPTH(DRAM_READ_REQ_FIFO_DEPTH),
        .TCQ(TCQ),
        .RANK_WIDTH(RANK_WIDTH)
    ) dram_control_unit_i (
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

        .d_next_wbuffer_addr(d_next_wbuffer_addr),
        // .d_req_checked_valid(d_req_checked_valid),
        // .d_req_checked_type(d_req_checked_type),
        .d_wbuffer_hit(d_wbuffer_hit),
        .d_tag_lhs(d_tag_lhs),
        .d_tag_lhs_valid(d_tag_lhs_valid),
        .d_tag_rhs(d_tag_rhs),
        .d_tag_rhs_valid(d_tag_rhs_valid),
        .d_sched_wbuffer_addr(d_sched_wbuffer_addr),
        .d_wr_wbuffer_addr(d_wr_wbuffer_addr),
        .d_alloc_wbuffer(d_alloc_wbuffer),
        .d_wbuffer_hit_cnt(d_wbuffer_hit_cnt),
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
        // wbuffer alloc
        .next_wbuffer_addr(next_wbuffer_addr),
        .alloc_wbuffer(alloc_wbuffer),
        // write request
        .wdata_in(cell_write_to_dram),
        .wdata_valid_in(cell_write_en),
        .cell_write_wbuffer_addr(cell_write_wbuffer_addr),
        .wr_en(dram_enqueue),
        .wr_dram_bucket_addr(dram_enqueue_bucket),
        .wr_wbuffer_addr(dram_enqueue_wbuffer),
        // read request
        .rd_en(dram_dequeue),
        .rd_dram_bucket_addr(dram_dequeue_bucket_out),
        .rd_wbuffer_addr(dram_dequeue_wbuffer_out),
        .rd_batch_prefetch_addr(batch_prefetch_addr),
        // data read to tx
        .rdata_out(cell_read_to_tx),
        .read_meta_out(cell_read_meta),
        .rdata_out_valid(cell_read_data_valid),
        .rdata_out_rd(cell_read_data_rd),
        // data read from dram
        .rdata_in(rdata_in),
        .rdata_in_valid(rdata_valid_in),
        .rdata_in_rd(rdata_rd_in),
        // data write to dram
        .wdata_out(wdata_out),
        .wdata_valid(wdata_valid_out),
        .wdata_rd(wdata_rd_out),
        // request to dram
        .req_out(req_out),
        .req_valid(req_valid_out),
        .req_rd(req_rd_out),
        // credit
        .increase_wbuffer_credit(increase_wbuffer_credit),
        // start signal
        .running(dram_control_running),
        .current_rank(next_rank),
        .median_rank(median_rank),
        .min_rank(min_rank)
    );

endmodule
