`timescale 1ns / 1ps

module dram_control_unit #(
    parameter CELL_DATA_WIDTH = 4096,
    parameter HBM_DATA_WIDTH = 256,
    parameter WBUFFER_ADDR_WIDTH = 8,
    parameter PREFETCH_ADDR_WIDTH = 10,
    parameter HBM_ADDR_WIDTH_PER_AXI_PORT = 23,
    parameter DRAM_BUCKET_ADDR_WIDTH = 16,
    parameter CELL_ID_WIDTH = 64,
    parameter REQ_TYPE_WIDTH = 1,
    parameter BURST_LENGTH = 4,
    parameter BATCH_SIZE = 1,
    parameter RBUFFER_FIFO_DEPTH = 32,
    parameter DRAM_READ_REQ_FIFO_DEPTH = 256,
    parameter DRAM_WRITE_REQ_FIFO_DEPTH = 256,
    parameter WBUFFER_READ_REQ_FIFO_DEPTH = 256,
    localparam REQ_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + REQ_TYPE_WIDTH + BURST_LENGTH,
    localparam SRAM_READ_META_WIDTH = PREFETCH_ADDR_WIDTH + CELL_ID_WIDTH,
    localparam DRAM_READ_META_WIDTH = SRAM_READ_META_WIDTH + DRAM_BUCKET_ADDR_WIDTH,
    parameter TCQ = 1
)(
    // clock and reset
    input clk,
    input rst_n,
    // write request
    input [CELL_DATA_WIDTH-1:0] wdata_in,
    input wr_en,
    input [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] wr_dram_addr,
    output [WBUFFER_ADDR_WIDTH-1:0] next_wbuffer_addr,
    output wreq_in_rd,
    // read request
    input rd_en,
    input [CELL_ID_WIDTH-1:0] rd_cell_id,
    input [PREFETCH_ADDR_WIDTH-1:0] rd_prefetch_addr,
    input [WBUFFER_ADDR_WIDTH-1:0] rd_wbuffer_addr,
    input [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] rd_dram_addr,
    output rreq_in_rd,
    // data read to tx
    output [CELL_DATA_WIDTH-1:0] rdata_out,
    output [DRAM_READ_META_WIDTH-1:0] read_meta_out,
    output rdata_out_valid,
    input rdata_out_rd,
    // data read from dram
    input [CELL_DATA_WIDTH-1:0] rdata_in,
    input rdata_in_valid,
    output rdata_in_rd,
    // data write to dram
    output [CELL_DATA_WIDTH-1:0] wdata_out,
    output reg wdata_valid,
    input wdata_rd,
    // request to dram
    output [REQ_WIDTH-1:0] req_out,
    output req_valid,
    input req_rd,
    // sram to dram credit send
    output increase_sram_to_dram_credit,
    output increase_dram_read_to_tx_credit,
    // start signal
    output running,
    // debug
    output d_wbuffer_read_en,
    output [WBUFFER_ADDR_WIDTH-1:0] d_wbuffer_read_addr,
    output d_rdata_wbuffer_data_valid,
    output d_rdata_wbuffer_meta_valid,
    output d_rdata_wbuffer_rd,
    output d_dram_write_running,
    output d_dram_read_running,
    output d_wbuffer_read_running,
    output d_read_data_wbuffer_running,
    output d_read_meta_wbuffer_running,
    output d_read_data_dram_running,
    output d_read_meta_dram_running,
    output d_scheduler_running,
    output d_wbuffer_running,
    output d_dram_cell_arbitrator_running,
    output d_internal_running
    );

    localparam DRAM_WRITE_REQ_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + WBUFFER_ADDR_WIDTH;
    localparam DRAM_READ_REQ_WIDTH = SRAM_READ_META_WIDTH + HBM_ADDR_WIDTH_PER_AXI_PORT + WBUFFER_ADDR_WIDTH;
    localparam WBUFFER_SIZE = 1 << WBUFFER_ADDR_WIDTH;
    localparam WBUFFER_READ_REQ_WIDTH = WBUFFER_ADDR_WIDTH + REQ_TYPE_WIDTH;

    localparam REQ_READ = 0;
    localparam REQ_WRITE = 1;

    wire [BURST_LENGTH-1:0] burst_len = (CELL_DATA_WIDTH / HBM_DATA_WIDTH) - 1;

    wire [DRAM_BUCKET_ADDR_WIDTH-1:0] wr_dram_bucket_addr;
    assign wr_dram_bucket_addr = wr_dram_addr[21:6];

    // req sched out
    wire [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] req_dram_addr;
    wire [WBUFFER_ADDR_WIDTH-1:0] req_wbuffer_addr;
    wire req_type;
    wire [DRAM_READ_META_WIDTH-1:0] req_read_meta;

    // wbuffer map
    reg [WBUFFER_SIZE-1:0] wbuffer_valid_map = 0;
    reg [DRAM_BUCKET_ADDR_WIDTH-1:0] wbuffer_id_map [0:WBUFFER_SIZE-1] = '{default: 0};

    // wbuffer read req
    wire [WBUFFER_READ_REQ_WIDTH-1:0] wbuffer_read_req_fifo_wdata;
    wire wbuffer_read_req_fifo_wdata_valid;
    wire wbuffer_read_req_fifo_wdata_rd;
    wire [WBUFFER_READ_REQ_WIDTH-1:0] wbuffer_read_req_fifo_rdata;
    wire wbuffer_read_req_fifo_rdata_rd;
    wire wbuffer_read_req_fifo_rdata_valid;

    // wbuffer read port
    wire [CELL_DATA_WIDTH-1:0] wbuffer_read_data;
    wire write_to_dram;
    wire [WBUFFER_ADDR_WIDTH-1:0] wbuffer_read_addr;
    wire wbuffer_read_en;

    // write req
    wire [DRAM_WRITE_REQ_WIDTH-1:0] wreq;
    wire wreq_valid;
    wire wreq_rd;

    // read req
    wire [DRAM_READ_REQ_WIDTH-1:0] rreq;
    wire rreq_rd;
    wire rreq_valid;

    // read data fifo
    wire [CELL_DATA_WIDTH-1:0] read_data_fifo_wbuffer_rdata;
    wire [CELL_DATA_WIDTH-1:0] read_data_fifo_wbuffer_wdata;
    reg read_data_fifo_wbuffer_wdata_valid = 0;
    wire read_data_fifo_wbuffer_rdata_rd;
    // wire read_data_fifo_wbuffer_wdata_valid;
    wire read_data_fifo_wbuffer_wdata_rd;

    wire [CELL_DATA_WIDTH-1:0] read_data_fifo_dram_rdata;
    wire [CELL_DATA_WIDTH-1:0] read_data_fifo_dram_wdata;
    wire read_data_fifo_dram_wdata_valid;
    wire read_data_fifo_dram_rdata_rd;
    wire read_data_fifo_dram_rdata_valid;
    wire read_data_fifo_dram_wdata_rd;

    // read meta fifo
    wire [DRAM_READ_META_WIDTH-1:0] read_meta_fifo_wbuffer_rdata;
    wire [DRAM_READ_META_WIDTH-1:0] read_meta_fifo_wbuffer_wdata;
    wire read_meta_fifo_wbuffer_wdata_valid;
    wire read_meta_fifo_wbuffer_rdata_rd;
    wire read_meta_fifo_wbuffer_rdata_valid;
    wire read_meta_fifo_wbuffer_wdata_rd;

    wire [DRAM_READ_META_WIDTH-1:0] read_meta_fifo_dram_rdata;
    wire [DRAM_READ_META_WIDTH-1:0] read_meta_fifo_dram_wdata;
    wire read_meta_fifo_dram_wdata_valid;
    wire read_meta_fifo_dram_rdata_rd;
    wire read_meta_fifo_dram_rdata_valid;
    wire read_meta_fifo_dram_wdata_rd;

    // cell arbitrator
    wire rdata_from_wbuffer_valid;
    wire rdata_from_wbuffer_rd;

    wire rdata_from_dram_valid;
    wire rdata_from_dram_rd;

    // start signal
    wire dram_write_running;
    wire dram_read_running;
    wire wbuffer_read_running;
    wire read_data_wbuffer_running;
    wire read_meta_wbuffer_running;
    wire read_data_dram_running;
    wire read_meta_dram_running;
    wire scheduler_running;
    wire wbuffer_running;
    wire dram_cell_arbitrator_running;
    reg internal_running = 0;

    assign running = 
        wbuffer_running &
        dram_write_running & 
        dram_read_running & 
        wbuffer_read_running & 
        read_data_wbuffer_running &
        read_meta_wbuffer_running &
        read_data_dram_running &
        read_meta_dram_running &
        dram_cell_arbitrator_running &
        scheduler_running &
        internal_running;

    assign d_wbuffer_running = wbuffer_running;
    assign d_dram_write_running = dram_write_running;
    assign d_dram_read_running = dram_read_running;
    assign d_wbuffer_read_running = wbuffer_read_running;
    assign d_read_data_wbuffer_running = read_data_wbuffer_running;
    assign d_read_meta_wbuffer_running = read_meta_wbuffer_running;
    assign d_read_data_dram_running = read_data_dram_running;
    assign d_read_meta_dram_running = read_meta_dram_running;
    assign d_dram_cell_arbitrator_running = dram_cell_arbitrator_running;
    assign d_scheduler_running = scheduler_running;
    assign d_internal_running = internal_running;

    assign req_out = {req_dram_addr, req_type, burst_len};

    assign wbuffer_read_req_fifo_wdata = {req_wbuffer_addr, req_type};

    // wbuffer read addr and dest
    assign write_to_dram = wbuffer_read_req_fifo_rdata[0];
    assign wbuffer_read_addr = wbuffer_read_req_fifo_rdata[WBUFFER_READ_REQ_WIDTH-1:1];

    // wbuffer read back pressure
    assign wbuffer_read_rd = wdata_valid ? wdata_rd : (read_data_fifo_wbuffer_wdata_valid ? read_data_fifo_wbuffer_wdata_rd : 1'b1); 

    // wbuffer read enable
    assign wbuffer_read_en = wbuffer_read_req_fifo_rdata_valid & wbuffer_read_rd;
    assign wbuffer_read_req_fifo_rdata_rd = wbuffer_read_rd;

    // credits
    assign increase_sram_to_dram_credit = wbuffer_read_en;
    assign increase_dram_read_to_tx_credit = rreq_valid && rreq_rd;

    // wbuffer read data
    assign wdata_out = wbuffer_read_data;
    assign read_data_fifo_wbuffer_wdata = wbuffer_read_data;

    // read meta data enqueue
    assign read_meta_fifo_wbuffer_wdata_valid
        = (~req_type) & wbuffer_read_req_fifo_wdata_valid;
    assign read_meta_fifo_dram_wdata_valid = req_valid & (~req_type);

    // read meta data
    assign read_meta_fifo_wbuffer_wdata = req_read_meta;
    assign read_meta_fifo_dram_wdata = req_read_meta;

    // rdata from wbuffer and dram arbitrator
    assign rdata_from_wbuffer_valid = read_data_fifo_wbuffer_rdata_valid & read_meta_fifo_wbuffer_rdata_valid;
    assign rdata_from_dram_valid = read_data_fifo_dram_rdata_valid & read_meta_fifo_dram_rdata_valid;

    // rdata fifo back pressure
    assign read_meta_fifo_wbuffer_rdata_rd = rdata_from_wbuffer_rd & rdata_from_wbuffer_valid;
    assign read_data_fifo_wbuffer_rdata_rd = rdata_from_wbuffer_rd & rdata_from_wbuffer_valid;
    assign read_meta_fifo_dram_rdata_rd = rdata_from_dram_rd & rdata_from_dram_valid;
    assign read_data_fifo_dram_rdata_rd = rdata_from_dram_rd & rdata_from_dram_valid;

    // rdata send out
    assign rdata_in_rd = read_data_fifo_dram_wdata_rd;
    assign read_data_fifo_dram_wdata_valid = rdata_in_valid;
    assign read_data_fifo_dram_wdata = rdata_in;

    // debug
    assign d_wbuffer_read_en = wbuffer_read_en;
    assign d_wbuffer_read_addr = wbuffer_read_addr;
    assign d_rdata_wbuffer_rd = rdata_from_wbuffer_rd;
    assign d_rdata_wbuffer_meta_valid = read_meta_fifo_wbuffer_rdata_valid;
    assign d_rdata_wbuffer_data_valid = read_data_fifo_wbuffer_rdata_valid;

    always @(posedge clk) begin
        if (~rst_n) begin
            internal_running <= #TCQ 0;
        end
        else begin
            internal_running <= #TCQ 1;
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            wdata_valid <= #TCQ 0;
            read_data_fifo_wbuffer_wdata_valid <= #TCQ 0;
        end
        else begin
            if (wbuffer_read_en) begin
                if (write_to_dram) begin
                    wdata_valid <= #TCQ 1;
                    read_data_fifo_wbuffer_wdata_valid <= #TCQ 0;
                end
                else begin
                    wdata_valid <= #TCQ 0;
                    read_data_fifo_wbuffer_wdata_valid <= #TCQ 1;
                end
            end
            else begin
                wdata_valid <= #TCQ 0;
                read_data_fifo_wbuffer_wdata_valid <= #TCQ 0;
            end
        end
    end

    integer i;
    always @(posedge clk) begin
        if (~rst_n) begin
            wbuffer_valid_map <= #TCQ 0;
        end
        else begin
            if (wr_en) begin
                wbuffer_valid_map[next_wbuffer_addr] <= #TCQ 1;
                wbuffer_id_map[next_wbuffer_addr] <= #TCQ wr_dram_bucket_addr;
            end
            if (wbuffer_read_req_fifo_wdata_valid) begin
                wbuffer_valid_map[req_wbuffer_addr] <= #TCQ 0;
            end
        end
    end

    wbuffer #(
        .DATA_WIDTH(CELL_DATA_WIDTH),
        .ADDR_WIDTH(WBUFFER_ADDR_WIDTH),
        .TCQ(TCQ)
    ) wbuffer_i (
        .clk(clk),
        .rst_n(rst_n),
        .rd_en(wbuffer_read_en),
        .r_addr(wbuffer_read_addr),
        .r_data(wbuffer_read_data),
        .wr_en(wr_en & wreq_in_rd),
        .w_data(wdata_in),
        .w_addr(next_wbuffer_addr),
        .next_free_addr(next_wbuffer_addr),
        .alloc_en(wr_en),
        .return_addr(wbuffer_read_addr),
        .free_en(wbuffer_read_en),
        .running(wbuffer_running)
    );

    fwft_fifo #(
        .DATA_WIDTH(WBUFFER_ADDR_WIDTH + REQ_TYPE_WIDTH),
        .DEPTH(WBUFFER_READ_REQ_FIFO_DEPTH),
        .TCQ(TCQ)
    ) fwft_fifo_wbuffer_read_req_i (
        .clk(clk),
        .rst_n(rst_n),
        .wdata_valid(wbuffer_read_req_fifo_wdata_valid),
        .wdata(wbuffer_read_req_fifo_wdata),
        .wdata_rd(wbuffer_read_req_fifo_wdata_rd),
        .rdata_rd(wbuffer_read_req_fifo_rdata_rd),
        .rdata(wbuffer_read_req_fifo_rdata),
        .rdata_valid(wbuffer_read_req_fifo_rdata_valid),
        .running(wbuffer_read_running)
    );

    fwft_fifo #(
        .DATA_WIDTH(DRAM_WRITE_REQ_WIDTH),
        .DEPTH(DRAM_WRITE_REQ_FIFO_DEPTH),
        .TCQ(TCQ)
    ) fwft_fifo_dram_write_req_i (
        .clk(clk),
        .rst_n(rst_n),
        .wdata_valid(wr_en),
        .wdata({wr_dram_addr, next_wbuffer_addr}),
        .wdata_rd(wreq_in_rd),
        .rdata_rd(wreq_rd),
        .rdata(wreq),
        .rdata_valid(wreq_valid),
        .running(dram_write_running)
    );

    fwft_fifo #(
        .DATA_WIDTH(DRAM_READ_REQ_WIDTH),
        .DEPTH(DRAM_READ_REQ_FIFO_DEPTH),
        .TCQ(TCQ)
    ) fwft_fifo_dram_read_req_i (
        .clk(clk),
        .rst_n(rst_n),
        .wdata_valid(rd_en),
        .wdata({rd_prefetch_addr, rd_cell_id, rd_dram_addr, rd_wbuffer_addr}),
        .wdata_rd(rreq_in_rd),
        .rdata_rd(rreq_rd),
        .rdata(rreq),
        .rdata_valid(rreq_valid),
        .running(dram_read_running)
    );

    read_first_scheduler #(
        .WBUFFER_ADDR_WIDTH(WBUFFER_ADDR_WIDTH),
        .HBM_ADDR_WIDTH_PER_AXI_PORT(HBM_ADDR_WIDTH_PER_AXI_PORT),
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .CELL_ID_WIDTH(CELL_ID_WIDTH),
        .BATCH_SIZE(BATCH_SIZE),
        .TCQ(TCQ)
    ) read_first_scheduler (
        .clk(clk),
        .rst_n(rst_n),
        .read_req_in(rreq),
        .read_req_valid(rreq_valid),
        .read_req_rd(rreq_rd),
        .write_req_in(wreq),
        .write_req_valid(wreq_valid),
        .write_req_rd(wreq_rd),
        .wbuffer_addr(req_wbuffer_addr),
        .dram_addr(req_dram_addr),
        .req_valid(req_valid),
        .req_type(req_type),
        .req_out_rd(req_rd),
        .wbuffer_read(wbuffer_read_req_fifo_wdata_valid),
        .wbuffer_read_rd(wbuffer_read_req_fifo_wdata_rd),
        .read_meta_out(req_read_meta),
        .read_meta_wbuffer_rd(read_meta_fifo_wbuffer_wdata_rd),
        .read_meta_dram_rd(read_meta_fifo_dram_wdata_rd),
        .wbuffer_valid_map(wbuffer_valid_map),
        .wbuffer_id_map(wbuffer_id_map),
        .running(scheduler_running)
    );

    fwft_fifo #(
        .DATA_WIDTH(CELL_DATA_WIDTH),
        .DEPTH(RBUFFER_FIFO_DEPTH),
        .TCQ(TCQ)
    ) fwft_fifo_dram_read_data_wbuffer_i (
        .clk(clk),
        .rst_n(rst_n),
        .wdata_valid(read_data_fifo_wbuffer_wdata_valid),
        .wdata(read_data_fifo_wbuffer_wdata),
        .wdata_rd(read_data_fifo_wbuffer_wdata_rd),
        .rdata_rd(read_data_fifo_wbuffer_rdata_rd),
        .rdata(read_data_fifo_wbuffer_rdata),
        .rdata_valid(read_data_fifo_wbuffer_rdata_valid),
        .running(read_data_wbuffer_running)
    );

    fwft_fifo #(
        .DATA_WIDTH(CELL_DATA_WIDTH),
        .DEPTH(RBUFFER_FIFO_DEPTH),
        .TCQ(TCQ)
    ) fwft_fifo_dram_read_data_dram_i (
        .clk(clk),
        .rst_n(rst_n),
        .wdata_valid(read_data_fifo_dram_wdata_valid),
        .wdata(read_data_fifo_dram_wdata),
        .wdata_rd(read_data_fifo_dram_wdata_rd),
        .rdata_rd(read_data_fifo_dram_rdata_rd),
        .rdata(read_data_fifo_dram_rdata),
        .rdata_valid(read_data_fifo_dram_rdata_valid),
        .running(read_data_dram_running)
    );

    fwft_fifo #(
        .DATA_WIDTH(DRAM_READ_META_WIDTH),
        .DEPTH(RBUFFER_FIFO_DEPTH),
        .TCQ(TCQ)
    ) fwft_fifo_dram_read_meta_wbuffer_i (
        .clk(clk),
        .rst_n(rst_n),
        .wdata_valid(read_meta_fifo_wbuffer_wdata_valid),
        .wdata(read_meta_fifo_wbuffer_wdata),
        .wdata_rd(read_meta_fifo_wbuffer_wdata_rd),
        .rdata_rd(read_meta_fifo_wbuffer_rdata_rd),
        .rdata(read_meta_fifo_wbuffer_rdata),
        .rdata_valid(read_meta_fifo_wbuffer_rdata_valid),
        .running(read_meta_wbuffer_running)
    );

    fwft_fifo #(
        .DATA_WIDTH(DRAM_READ_META_WIDTH),
        .DEPTH(RBUFFER_FIFO_DEPTH),
        .TCQ(TCQ)
    ) fwft_fifo_dram_read_meta_dram_i (
        .clk(clk),
        .rst_n(rst_n),
        .wdata_valid(read_meta_fifo_dram_wdata_valid),
        .wdata(read_meta_fifo_dram_wdata),
        .wdata_rd(read_meta_fifo_dram_wdata_rd),
        .rdata_rd(read_meta_fifo_dram_rdata_rd),
        .rdata(read_meta_fifo_dram_rdata),
        .rdata_valid(read_meta_fifo_dram_rdata_valid),
        .running(read_meta_dram_running)
    );

    dram_cell_arbitrator #(
        .DATA_WIDTH(CELL_DATA_WIDTH),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .CELL_ID_WIDTH(CELL_ID_WIDTH),
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .TCQ(TCQ)
    ) dram_cell_arbitrator_i (
        .clk(clk),
        .rst_n(rst_n),
        .rdata_in_0(read_data_fifo_wbuffer_rdata),
        .read_meta_in_0(read_meta_fifo_wbuffer_rdata),
        .rdata_valid_in_0(rdata_from_wbuffer_valid),
        .rdata_rd_in_0(rdata_from_wbuffer_rd),
        .rdata_in_1(read_data_fifo_dram_rdata),
        .read_meta_in_1(read_meta_fifo_dram_rdata),
        .rdata_valid_in_1(rdata_from_dram_valid),
        .rdata_rd_in_1(rdata_from_dram_rd),
        .rdata_out(rdata_out),
        .read_meta_out(read_meta_out),
        .rdata_valid_out(rdata_out_valid),
        .rdata_rd_out(rdata_out_rd),
        .running(dram_cell_arbitrator_running)
    );

endmodule
