`timescale 1ns / 1ps

module dram_packet_buffer #(
    parameter CELL_DATA_WIDTH = 4096,
    parameter CELL_NUM_WIDTH = 5,
    parameter PORT_NUM = 8,
    parameter PORT_WIDTH = 3,
    parameter DRAM_BUCKET_ADDR_WIDTH = 18,
    parameter WBUFFER_ADDR_WIDTH = 6,
    parameter HBM_ADDR_WIDTH_PER_AXI_PORT = 23,
    parameter REQ_TYPE_WIDTH = 1,
    parameter PREFETCH_ADDR_WIDTH = 9,
    parameter CELL_ID_WIDTH = 64,
    parameter RBUFFER_FIFO_DEPTH = 64,
    parameter DRAM_READ_REQ_FIFO_DEPTH = 512,
    parameter PACKED_CELL_NUM = 30,
    localparam REQ_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + REQ_TYPE_WIDTH,
    localparam SRAM_READ_META_WIDTH = PREFETCH_ADDR_WIDTH + CELL_ID_WIDTH,
    localparam DRAM_READ_META_WIDTH = SRAM_READ_META_WIDTH + DRAM_BUCKET_ADDR_WIDTH,
    parameter TCQ = 1
) (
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
    // dram dequeue
    input dram_read_en,
    input [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_dequeue_bucket,
    input [PORT_WIDTH-1:0] dram_dequeue_port,
    input [PREFETCH_ADDR_WIDTH-1:0] dram_dequeue_prefetch_buffer,
    input [CELL_ID_WIDTH-1:0] dram_dequeue_cell_id,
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
    // congestion manager
    output free_dram_bucket,
    // credits
    output increase_wbuffer_credit,
    output reg increase_dram_voq_credit [0:PORT_NUM-1],
    // start signal
    output reg running,
    // debug
    output d_dram_enqueue_running,
    output d_dram_dequeue_running,
    output d_dram_control_running,
    output d_dram_bucket_list_running,
    output d_dram_bucket_ref_cnt_running,
    output d_dram_load_balance_running
);

    // dram bucket
    wire [DRAM_BUCKET_ADDR_WIDTH-1:0] next_dram_bucket_addr;
    wire [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_bucket_addr_returned;
    wire alloc_dram_bucket;

    wire dram_enqueue_in;
    wire [PORT_WIDTH-1:0] dram_dequeue_port_out;

    // wdata and wreq
    wire [CELL_DATA_WIDTH-1:0] cell_write_to_dram;
    wire wr_en;
    wire [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] wr_dram_addr;
    wire [WBUFFER_ADDR_WIDTH-1:0] next_wbuffer_addr;

    // rdata and rreq
    wire rd_en;
    wire [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] rd_dram_addr;
    wire [PREFETCH_ADDR_WIDTH-1:0] rd_prefetch_addr;
    wire [CELL_ID_WIDTH-1:0] rd_cell_id;

    // convert dram read meta to sram read meta
    wire [DRAM_READ_META_WIDTH-1:0] dram_read_meta;
    wire [DRAM_BUCKET_ADDR_WIDTH-1:0] read_dram_bucket_addr;
    assign {read_dram_bucket_addr, read_meta_out} = dram_read_meta;

    // start signal
    wire dram_enqueue_running;
    wire dram_dequeue_running;
    wire dram_control_running;
    wire dram_bucket_list_running;
    wire dram_bucket_ref_cnt_running;
    wire dram_load_balance_running;

    // debug
    assign d_dram_enqueue_running = dram_enqueue_running;
    assign d_dram_dequeue_running = dram_dequeue_running;
    assign d_dram_control_running = dram_control_running;
    assign d_dram_bucket_list_running = dram_bucket_list_running;
    assign d_dram_bucket_ref_cnt_running = dram_bucket_ref_cnt_running;
    assign d_dram_load_balance_running = dram_load_balance_running;

    always @(posedge clk) begin
        if (~rst_n) begin
            running <= #TCQ 0;
        end
        else begin
            running <= #TCQ dram_enqueue_running &
                dram_dequeue_running &
                dram_control_running &
                dram_bucket_list_running &
                dram_bucket_ref_cnt_running &
                dram_load_balance_running;
        end
    end

    integer i;

    // credit
    always @(*) begin
        for (i = 0; i < PORT_NUM; i++) begin
            if (i == dram_dequeue_port_out && dram_dequeue) begin
                increase_dram_voq_credit[dram_dequeue_port_out] = 1;
            end
            else begin
                increase_dram_voq_credit[dram_dequeue_port_out] = 0;
            end
        end
    end

    dram_enqueue #(
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .PORT_WIDTH(PORT_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .HBM_ADDR_WIDTH_PER_AXI_PORT(HBM_ADDR_WIDTH_PER_AXI_PORT),
        .WBUFFER_ADDR_WIDTH(WBUFFER_ADDR_WIDTH),
        .PACKED_CELL_NUM(PACKED_CELL_NUM),
        .TCQ(TCQ)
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
        // data to wbuffer
        .cell_write_out(cell_write_to_dram),
        .wr_en(wr_en),
        .wr_dram_addr(wr_dram_addr),
        // dram enqueue
        .dram_enqueue_in(dram_enqueue_in),
        .dram_enqueue(dram_enqueue),
        .dram_enqueue_port(dram_enqueue_port),
        .dram_enqueue_cell_num(dram_enqueue_cell_num),
        .dram_enqueue_bucket(dram_enqueue_bucket),
        // start signal
        .running(dram_enqueue_running)
    );

    dram_dequeue #(
        .PORT_WIDTH(PORT_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .HBM_ADDR_WIDTH_PER_AXI_PORT(HBM_ADDR_WIDTH_PER_AXI_PORT),
        .CELL_ID_WIDTH(CELL_ID_WIDTH),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .PACKED_CELL_NUM(PACKED_CELL_NUM),
        .TCQ(TCQ)
    ) dram_dequeue_i (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // dram dequeue
        .dram_read_en(dram_read_en),
        .dram_dequeue_port(dram_dequeue_port),
        .dram_dequeue_bucket(dram_dequeue_bucket),
        .dram_dequeue_cell_id(dram_dequeue_cell_id),
        .dram_dequeue_prefetch_buffer(dram_dequeue_prefetch_buffer),
        .dram_dequeue(dram_dequeue),
        .dram_dequeue_port_out(dram_dequeue_port_out),
        // dram read req
        .rd_en(rd_en),
        .rd_dram_addr(rd_dram_addr),
        .rd_prefetch_addr(rd_prefetch_addr),
        .rd_cell_id(rd_cell_id),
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

    wire ref_cnt_update_en;
    assign ref_cnt_update_en = dram_read_to_tx & dram_read_to_tx_rd;
    wire [DRAM_BUCKET_ADDR_WIDTH-1:0] ref_cnt_update_addr;
    assign ref_cnt_update_addr = read_dram_bucket_addr;

    dram_bucket_ref_cnt #(
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .PACKED_CELL_NUM(PACKED_CELL_NUM),
        .TCQ(TCQ)
    ) dram_bucket_ref_cnt_i (
        // clock and rst_n
        .clk(clk),
        .rst_n(rst_n),
        // update ref cnt
        .ref_cnt_update_en(ref_cnt_update_en),
        .ref_cnt_update_addr(ref_cnt_update_addr),
        // free en
        .free_dram_bucket(free_dram_bucket),
        .dram_bucket_addr_returned(dram_bucket_addr_returned),
        // start signal
        .running(dram_bucket_ref_cnt_running)
    );

    dram_control_unit #(
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .WBUFFER_ADDR_WIDTH(WBUFFER_ADDR_WIDTH),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .HBM_ADDR_WIDTH_PER_AXI_PORT(HBM_ADDR_WIDTH_PER_AXI_PORT),
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .CELL_ID_WIDTH(CELL_ID_WIDTH),
        .REQ_TYPE_WIDTH(REQ_TYPE_WIDTH),
        .BATCH_SIZE(PACKED_CELL_NUM),
        .RBUFFER_FIFO_DEPTH(RBUFFER_FIFO_DEPTH),
        .DRAM_READ_REQ_FIFO_DEPTH(DRAM_READ_REQ_FIFO_DEPTH),
        .TCQ(TCQ)
    ) dram_control_unit_i (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // write request
        .wdata_in(cell_write_to_dram),
        .wr_en(wr_en),
        .wr_dram_addr(wr_dram_addr),
        .dram_enqueue(dram_enqueue_in),
        // read request
        .rd_en(rd_en),
        .rd_cell_id(rd_cell_id),
        .rd_prefetch_addr(rd_prefetch_addr),
        .rd_dram_addr(rd_dram_addr),
        // data read to tx
        .rdata_out(dram_read_data_out),
        .read_meta_out(dram_read_meta),
        .rdata_out_valid(dram_read_to_tx),
        .rdata_out_rd(dram_read_to_tx_rd),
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
        .running(dram_control_running)
    );

endmodule