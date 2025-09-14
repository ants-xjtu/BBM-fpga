`timescale 1ns / 1ps

module dram_packet_buffer #(
    parameter CELL_DATA_WIDTH = 4096,
    parameter CELL_NUM_WIDTH = 5,
    parameter PORT_NUM = 16,
    parameter PORT_WIDTH = 4,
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
    parameter RBUFFER_FIFO_DEPTH = 32,
    parameter DRAM_READ_REQ_FIFO_DEPTH = 256,
    parameter DRAM_WRITE_REQ_FIFO_DEPTH = 256,
    parameter WBUFFER_READ_REQ_FIFO_DEPTH = 256,
    parameter PACKED_CELL_NUM = 30,
    localparam REQ_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + REQ_TYPE_WIDTH + BURST_LENGTH,
    localparam SRAM_READ_META_WIDTH = PREFETCH_ADDR_WIDTH + CELL_ID_WIDTH,
    localparam DRAM_READ_META_WIDTH = SRAM_READ_META_WIDTH + DRAM_BUCKET_ADDR_WIDTH,
    parameter TCQ = 1
) (
    // clock and reset
    input clk,
    input rst_n,
    // dram write
    input dram_write_en,
    output dram_write_rd,
    input [CELL_DATA_WIDTH-1:0] cell_sram_to_dram,
    input [PORT_WIDTH-1:0] cell_sram_to_dram_port,
    // dram enqueue
    output dram_enqueue,
    output [PORT_WIDTH-1:0] dram_enqueue_port,
    output [CELL_NUM_WIDTH-1:0] dram_enqueue_cell_num,
    output [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_enqueue_bucket,
    output [WBUFFER_ADDR_WIDTH-1:0] dram_enqueue_wbuffer,
    // dram dequeue
    input dram_read_en,
    input [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_dequeue_bucket,
    input [WBUFFER_ADDR_WIDTH-1:0] dram_dequeue_wbuffer,
    input [PORT_WIDTH-1:0] dram_dequeue_port,
    input [CELL_NUM_WIDTH-1:0] dram_dequeue_cell_num,
    input [PREFETCH_ADDR_WIDTH-1:0] dram_dequeue_prefetch_buffer,
    input [CELL_ID_WIDTH-1:0] dram_dequeue_cell_id,
    output dram_dequeue,
    // dram read data out
    output [CELL_DATA_WIDTH-1:0] dram_read_data_out,
    output [SRAM_READ_META_WIDTH-1:0] read_meta_out,
    output dram_read_to_tx,
    input dram_read_to_tx_rd,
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
    output free_dram_bucket,
    // credits
    output increase_sram_to_dram_credit,
    output increase_dram_read_to_tx_credit,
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

    // reset tree
    // (* keep = "true" *) reg rst_dram_enqueue_n = 0;
    // (* keep = "true" *) reg rst_dram_dequeue_n = 0;
    // (* keep = "true" *) reg rst_dram_bucket_list_n = 0;
    // (* keep = "true" *) reg rst_dram_bucket_ref_cnt_n = 0;
    // (* keep = "true" *) reg rst_dram_control_n = 0;
    // (* keep = "true" *) reg rst_dram_load_balance_n = 0;

    // always @(posedge clk) begin
    //     rst_dram_enqueue_n <= #TCQ rst_n;
    //     rst_dram_dequeue_n <= #TCQ rst_n;
    //     rst_dram_bucket_list_n <= #TCQ rst_n;
    //     rst_dram_bucket_ref_cnt_n <= #TCQ rst_n;
    //     rst_dram_control_n <= #TCQ rst_n;
    //     rst_dram_load_balance_n <= #TCQ rst_n;
    // end

    // dram bucket
    wire [DRAM_BUCKET_ADDR_WIDTH-1:0] next_dram_bucket_addr;
    wire [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_bucket_addr_returned;
    wire alloc_dram_bucket;

    // wdata and wreq
    wire [CELL_DATA_WIDTH-1:0] cell_write_to_dram;
    wire wr_en;
    wire [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] wr_dram_addr;
    wire [WBUFFER_ADDR_WIDTH-1:0] next_wbuffer_addr;
    wire wreq_rd;

    // rdata and rreq
    wire rd_en;
    wire rreq_rd;
    wire [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] rd_dram_addr;
    wire [WBUFFER_ADDR_WIDTH-1:0] rd_wbuffer_addr;
    wire [PREFETCH_ADDR_WIDTH-1:0] rd_prefetch_addr;
    wire [CELL_ID_WIDTH-1:0] rd_cell_id;

    // dram load balance
    wire [CELL_DATA_WIDTH-1:0] wdata;
    wire wdata_valid;
    wire wdata_rd;
    wire [CELL_DATA_WIDTH-1:0] rdata;
    wire rdata_valid;
    wire rdata_rd;
    wire [REQ_WIDTH-1:0] req;
    wire req_valid;
    wire req_rd;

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

    dram_enqueue #(
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .PORT_NUM(PORT_NUM),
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
        .dram_write_rd(dram_write_rd),
        .cell_sram_to_dram(cell_sram_to_dram),
        .cell_sram_to_dram_port(cell_sram_to_dram_port),
        // dram bucket buffer alloc
        .next_dram_bucket_addr(next_dram_bucket_addr),
        .alloc_dram_bucket(alloc_dram_bucket),
        // data to wbuffer
        .cell_write_out(cell_write_to_dram),
        .wr_en(wr_en),
        .wr_dram_addr(wr_dram_addr),
        .next_wbuffer_addr(next_wbuffer_addr),
        .wr_rd(wreq_rd),
        // dram enqueue
        .dram_enqueue(dram_enqueue),
        .dram_enqueue_port(dram_enqueue_port),
        .dram_enqueue_cell_num(dram_enqueue_cell_num),
        .dram_enqueue_bucket(dram_enqueue_bucket),
        .dram_enqueue_wbuffer(dram_enqueue_wbuffer),
        // start signal
        .running(dram_enqueue_running)
    );

    dram_dequeue #(
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .PORT_NUM(PORT_NUM),
        .PORT_WIDTH(PORT_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .HBM_ADDR_WIDTH_PER_AXI_PORT(HBM_ADDR_WIDTH_PER_AXI_PORT),
        .WBUFFER_ADDR_WIDTH(WBUFFER_ADDR_WIDTH),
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
        .dram_dequeue_cell_num(dram_dequeue_cell_num),
        .dram_dequeue_bucket(dram_dequeue_bucket),
        .dram_dequeue_wbuffer(dram_dequeue_wbuffer),
        .dram_dequeue_cell_id(dram_dequeue_cell_id),
        .dram_dequeue_prefetch_buffer(dram_dequeue_prefetch_buffer),
        .dram_dequeue(dram_dequeue),
        // dram read req
        .rd_en(rd_en),
        .rd_dram_addr(rd_dram_addr),
        .rd_wbuffer_addr(rd_wbuffer_addr),
        .rd_prefetch_addr(rd_prefetch_addr),
        .rd_cell_id(rd_cell_id),
        .rreq_rd(rreq_rd),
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
        .HBM_DATA_WIDTH(HBM_DATA_WIDTH),
        .WBUFFER_ADDR_WIDTH(WBUFFER_ADDR_WIDTH),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .HBM_ADDR_WIDTH_PER_AXI_PORT(HBM_ADDR_WIDTH_PER_AXI_PORT),
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .CELL_ID_WIDTH(CELL_ID_WIDTH),
        .REQ_TYPE_WIDTH(REQ_TYPE_WIDTH),
        .BURST_LENGTH(BURST_LENGTH),
        .BATCH_SIZE(PACKED_CELL_NUM),
        .RBUFFER_FIFO_DEPTH(RBUFFER_FIFO_DEPTH),
        .DRAM_READ_REQ_FIFO_DEPTH(DRAM_READ_REQ_FIFO_DEPTH),
        .DRAM_WRITE_REQ_FIFO_DEPTH(DRAM_WRITE_REQ_FIFO_DEPTH),
        .WBUFFER_READ_REQ_FIFO_DEPTH(WBUFFER_READ_REQ_FIFO_DEPTH),
        .TCQ(TCQ)
    ) dram_control_unit_i (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // write request
        .wdata_in(cell_write_to_dram),
        .wr_en(wr_en),
        .wr_dram_addr(wr_dram_addr),
        .next_wbuffer_addr(next_wbuffer_addr),
        .wreq_in_rd(wreq_rd),
        // read request
        .rd_en(rd_en),
        .rd_cell_id(rd_cell_id),
        .rd_prefetch_addr(rd_prefetch_addr),
        .rd_wbuffer_addr(rd_wbuffer_addr),
        .rd_dram_addr(rd_dram_addr),
        .rreq_in_rd(rreq_rd),
        // data read to tx
        .rdata_out(dram_read_data_out),
        .read_meta_out(dram_read_meta),
        .rdata_out_valid(dram_read_to_tx),
        .rdata_out_rd(dram_read_to_tx_rd),
        // data read from dram
        .rdata_in(rdata),
        .rdata_in_valid(rdata_valid),
        .rdata_in_rd(rdata_rd),
        // data write to dram
        .wdata_out(wdata),
        .wdata_valid(wdata_valid),
        .wdata_rd(wdata_rd),
        // request to dram
        .req_out(req),
        .req_valid(req_valid),
        .req_rd(req_rd),
        // credit
        .increase_sram_to_dram_credit(increase_sram_to_dram_credit),
        .increase_dram_read_to_tx_credit(increase_dram_read_to_tx_credit),
        // start signal
        .running(dram_control_running)
    );

    dram_load_balance #(
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .TXN_DATA_WIDTH(TXN_DATA_WIDTH),
        .HBM_DATA_WIDTH(HBM_DATA_WIDTH),
        .AXI_PORT_NUM(AXI_PORT_NUM),
        .AXI_PORT_WIDTH(AXI_PORT_WIDTH),
        .BURST_LENGTH(BURST_LENGTH),
        .REQ_TYPE_WIDTH(REQ_TYPE_WIDTH),
        .TCQ(TCQ)
    ) dram_load_balance_i(
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // data read from wbuffer
        .wdata_in(wdata),
        .wdata_valid_in(wdata_valid),
        .wdata_rd_in(wdata_rd),
        // data write to dram
        .wdata_out(wdata_out),
        .wdata_valid_out(wdata_valid_out),
        .wdata_rd_out(wdata_rd_out),
        // req from scheduler
        .req_in(req),
        .req_valid_in(req_valid),
        .req_rd_in(req_rd),
        // req to dram
        .req_out(req_out),
        .req_valid_out(req_valid_out),
        .req_rd_out(req_rd_out),
        // data read to port
        .rdata_in(rdata_in),
        .rdata_valid_in(rdata_valid_in),
        .rdata_rd_in(rdata_rd_in),
        // data read from dram
        .rdata_out(rdata),
        .rdata_valid_out(rdata_valid),
        .rdata_rd_out(rdata_rd),
        // start signal
        .running(dram_load_balance_running)
    );

endmodule