`timescale 1ns / 1ps

module buffer_manager #(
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
    parameter PACKED_CELL_NUM = 30,
    parameter CONGEST_HIGH_TH = 3072,
    parameter CONGEST_LOW_TH = 512,
    localparam REQ_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + REQ_TYPE_WIDTH + BURST_LENGTH,
    localparam SRAM_READ_META_WIDTH = PREFETCH_ADDR_WIDTH + CELL_ID_WIDTH,
    parameter TCQ = 1
)(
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
    // sram dequeue
    input sram_read_to_tx_in,
    input [PORT_WIDTH-1:0] sram_dequeue_tx_port_in,
    input [CELL_NUM_WIDTH-1:0] sram_dequeue_tx_cell_num_in,
    input [SRAM_ADDR_WIDTH-1:0] sram_dequeue_tx_start_buffer_in,
    input [PREFETCH_ADDR_WIDTH-1:0] sram_dequeue_tx_prefetch_buffer_in,
    input [CELL_ID_WIDTH-1:0] sram_dequeue_tx_cell_id_in,
    input sram_read_to_tx_first_in,
    input sram_dequeue_tx_in,
    input sram_read_to_dram_in,
    input [PORT_WIDTH-1:0] sram_dequeue_dram_port_in,
    input [CELL_NUM_WIDTH-1:0] sram_dequeue_dram_cell_num_in,
    input [SRAM_ADDR_WIDTH-1:0] sram_dequeue_dram_start_buffer_in,
    input sram_read_to_dram_first_in,
    input sram_dequeue_dram_in,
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
    // sram read data
    output [CELL_DATA_WIDTH-1:0] sram_read_data_out,
    output [SRAM_READ_META_WIDTH-1:0] sram_read_meta_out,
    output sram_read_to_tx_out,
    input sram_read_to_tx_rd_out,
    // dram read data
    output [CELL_DATA_WIDTH-1:0] dram_read_data_out,
    output [SRAM_READ_META_WIDTH-1:0] dram_read_meta_out,
    output dram_read_to_tx,
    input dram_read_to_tx_rd_out,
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
    // credits manager
    output increase_sram_to_dram_credit,
    output [WBUFFER_ADDR_WIDTH:0] sram_to_dram_credit_received,
    output increase_sram_read_to_tx_credit,
    output [$clog2(SRAM_READ_REQ_FIFO_DEPTH):0] sram_read_to_tx_credit_received,
    output increase_sram_read_to_dram_credit,
    output [$clog2(SRAM_READ_REQ_FIFO_DEPTH):0] sram_read_to_dram_credit_received,
    output increase_dram_read_to_tx_credit,
    output [$clog2(DRAM_READ_REQ_FIFO_DEPTH):0] dram_read_to_tx_credit_received,
    input alloc_dram_bucket,
    // start signal
    output reg running,
    // debug
    output d_sram_packet_buffer_running,
    output d_dram_packet_buffer_running,
    output d_congestion_manager_running,
    output [SRAM_ADDR_WIDTH-1:0] d_sram_write_addr,
    output [SRAM_ADDR_WIDTH-1:0] d_last_free_addr
);

    // reset tree
    // (* keep = "true" *) reg rst_sram_packet_buffer_n = 0;
    // (* keep = "true" *) reg rst_dram_packet_buffer_n = 0;
    // (* keep = "true" *) reg rst_congestion_manager_n = 0;

    // always @(posedge clk) begin
    //     rst_sram_packet_buffer_n <= #TCQ rst_n;
    //     rst_dram_packet_buffer_n <= #TCQ rst_n;
    //     rst_congestion_manager_n <= #TCQ rst_n;
    // end

    // sram read
    wire sram_read_to_dram;
    wire sram_read_to_dram_rd;
    wire [PORT_NUM-1:0] sram_read_port;
    wire sram_read_en;

    // congestion manager
    wire pkt_drop;
    wire sram_write_en;
    wire dram_dequeue;
    wire sram_dequeue;
    wire [CELL_NUM_WIDTH-1:0] sram_dequeue_cell_num;
    wire [PORT_WIDTH-1:0] sram_dequeue_port;
    wire free_dram_bucket;

    assign sram_to_dram_credit_received = 1;
    assign sram_read_to_tx_credit_received = 1;
    assign sram_read_to_dram_credit_received = 1;
    assign dram_read_to_tx_credit_received = 1;

    // start signal
    wire sram_packet_buffer_running;
    wire dram_packet_buffer_running;
    wire congestion_manager_running;

    assign d_sram_packet_buffer_running = sram_packet_buffer_running;
    assign d_dram_packet_buffer_running = dram_packet_buffer_running;
    assign d_congestion_manager_running = congestion_manager_running;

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
        .TCQ(TCQ)
    ) sram_packet_buffer_i (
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
        .free_sram_cells(free_sram_cells),
        .sram_voq_len(sram_voq_len),
        .sram_write_en(sram_write_en),
        .sram_read_en(sram_read_en),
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
        .sram_dequeue_out(sram_dequeue),
        .sram_dequeue_cell_num_out(sram_dequeue_cell_num),
        .sram_dequeue_port_out(sram_dequeue_port),
        // sram read data
        .sram_read_to_tx_out(sram_read_to_tx_out),
        .sram_read_to_dram_out(sram_read_to_dram),
        .sram_read_data_out(sram_read_data_out),
        .sram_read_port_out(sram_read_port),
        .sram_read_meta_out(sram_read_meta_out),
        .sram_read_to_tx_rd_out(sram_read_to_tx_rd_out),
        .sram_read_to_dram_rd_out(sram_read_to_dram_rd),
        // credits
        .increase_sram_read_to_tx_credit(increase_sram_read_to_tx_credit),
        .increase_sram_read_to_dram_credit(increase_sram_read_to_dram_credit),
        // start signal
        .running(sram_packet_buffer_running),
        // debug
        .d_sram_write_addr(d_sram_write_addr),
        .d_last_free_addr(d_last_free_addr)
    );

    dram_packet_buffer #(
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .PORT_NUM(PORT_NUM),
        .PORT_WIDTH(PORT_WIDTH),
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
        .RBUFFER_FIFO_DEPTH(RBUFFER_FIFO_DEPTH),
        .DRAM_READ_REQ_FIFO_DEPTH(DRAM_READ_REQ_FIFO_DEPTH),
        .DRAM_WRITE_REQ_FIFO_DEPTH(DRAM_WRITE_REQ_FIFO_DEPTH),
        .WBUFFER_READ_REQ_FIFO_DEPTH(WBUFFER_READ_REQ_FIFO_DEPTH),
        .PACKED_CELL_NUM(PACKED_CELL_NUM),
        .TCQ(TCQ)
    ) dram_packet_buffer_i (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // dram write
        .dram_write_en(sram_read_to_dram),
        .dram_write_rd(sram_read_to_dram_rd),
        .cell_sram_to_dram(sram_read_data_out),
        .cell_sram_to_dram_port(sram_read_port),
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
        // congestion manager
        .free_dram_bucket(free_dram_bucket),
        // credits
        .increase_dram_read_to_tx_credit(increase_dram_read_to_tx_credit),
        .increase_sram_to_dram_credit(increase_sram_to_dram_credit),
        // start signal
        .running(dram_packet_buffer_running)
    );

    congestion_manager #(
        .PORT_NUM(PORT_NUM),
        .PORT_WIDTH(PORT_WIDTH),
        .SRAM_ADDR_WIDTH(SRAM_ADDR_WIDTH),
        .PD_NUM_WIDTH(PD_NUM_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .CONGEST_HIGH_TH(CONGEST_HIGH_TH),
        .CONGEST_LOW_TH(CONGEST_LOW_TH),
        .TCQ(TCQ)
    ) congestion_manager_i (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // pkt num
        .total_pkt(total_pd),
        .accepted_pkt(accepted_pd),
        .dropped_pkt(dropped_pd),
        .sram_buffered_pkt(sram_buffered_pd),
        .dram_buffered_pkt(dram_buffered_pd),
        // cell num
        .free_sram_cells(free_sram_cells),
        // dram bucket num
        .free_dram_buckets(free_dram_buckets),
        // queue
        .sram_voq_len(sram_voq_len),
        .sram_voq_enter_congest_state(sram_voq_enter_congest_state),
        .sram_voq_remove_congest_state(sram_voq_remove_congest_state),
        // control signal
        .sram_enqueue(sram_enqueue),
        .sram_enqueue_port(sram_enqueue_port),
        .sram_enqueue_cell_num(sram_enqueue_cell_num),
        .sram_dequeue(sram_dequeue),
        .sram_dequeue_port(sram_dequeue_port),
        .sram_dequeue_cell_num(sram_dequeue_cell_num),
        .dram_enqueue(dram_enqueue),
        .dram_enqueue_packed_pkt_num(PACKED_CELL_NUM / 3),
        .dram_dequeue(dram_dequeue),
        .dram_dequeue_packed_pkt_num(PACKED_CELL_NUM / 3),
        .pkt_drop(pkt_drop),
        .sram_write_en(sram_write_en),
        .sram_read_en(sram_read_en),
        .alloc_dram_bucket(alloc_dram_bucket),
        .free_dram_bucket(free_dram_bucket),
        // start signal
        .running(congestion_manager_running)
    );

endmodule