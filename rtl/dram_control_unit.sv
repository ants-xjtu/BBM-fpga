`timescale 1ns / 1ps

module dram_control_unit #(
    parameter CELL_DATA_WIDTH = 4096,
    parameter CELL_NUM_WIDTH = 5,
    parameter WBUFFER_ADDR_WIDTH = 6,
    parameter PREFETCH_ADDR_WIDTH = 9,
    parameter HBM_ADDR_WIDTH_PER_AXI_PORT = 23,
    parameter DRAM_BUCKET_ADDR_WIDTH = 18,
    parameter CELL_ID_WIDTH = 64,
    parameter REQ_TYPE_WIDTH = 1,
    parameter BATCH_SIZE = 1,
    parameter RBUFFER_FIFO_DEPTH = 64,
    parameter DRAM_READ_REQ_FIFO_DEPTH = 512,
    localparam REQ_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + REQ_TYPE_WIDTH,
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
    output dram_enqueue,
    // read request
    input rd_en,
    input [CELL_ID_WIDTH-1:0] rd_cell_id,
    input [PREFETCH_ADDR_WIDTH-1:0] rd_prefetch_addr,
    input [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] rd_dram_addr,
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
    output increase_wbuffer_credit,
    // start signal
    output reg running,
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
    output d_dram_cell_arbitrator_running
    );

    localparam DRAM_WRITE_REQ_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + WBUFFER_ADDR_WIDTH;
    localparam DRAM_READ_REQ_WIDTH = SRAM_READ_META_WIDTH + HBM_ADDR_WIDTH_PER_AXI_PORT;
    localparam WBUFFER_READ_REQ_WIDTH = WBUFFER_ADDR_WIDTH + 1;
    localparam DRAM_WRITE_REQ_FIFO_DEPTH = 1 << WBUFFER_ADDR_WIDTH;

    localparam REQ_READ = 0;
    localparam REQ_WRITE = 1;

    wire [DRAM_BUCKET_ADDR_WIDTH-1:0] wr_dram_bucket_addr;
    assign wr_dram_bucket_addr = wr_dram_addr[21:6];

    wire [WBUFFER_ADDR_WIDTH-1:0] next_wbuffer_addr;

    // req sched out
    wire [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] req_dram_addr;
    wire [WBUFFER_ADDR_WIDTH-1:0] req_wbuffer_addr;
    wire req_type;
    wire [DRAM_READ_META_WIDTH-1:0] req_read_meta;
    wire last_write_cell;

    // wbuffer read req
    wire [WBUFFER_READ_REQ_WIDTH-1:0] wbuffer_read_req_fifo_wdata;
    wire wbuffer_read_req_fifo_wdata_valid;
    wire [WBUFFER_READ_REQ_WIDTH-1:0] wbuffer_read_req_fifo_rdata;
    wire wbuffer_read_req_fifo_rdata_rd;
    wire wbuffer_read_req_fifo_rdata_valid;

    // wbuffer read port
    wire [CELL_DATA_WIDTH-1:0] wbuffer_read_data;
    wire [WBUFFER_ADDR_WIDTH-1:0] wbuffer_read_addr;
    wire wbuffer_read_en;
    wire wbuffer_read_last_cell;
    reg last_write_cell_reg;

    // write req
    wire [DRAM_WRITE_REQ_WIDTH-1:0] wreq;
    wire wreq_valid;
    wire wreq_rd;

    // read req
    wire [DRAM_READ_REQ_WIDTH-1:0] rreq;
    wire rreq_rd;
    wire rreq_valid;

    // read data fifo
    reg read_data_fifo_dram_rdata_rd;
    wire read_data_fifo_dram_rdata_valid;
    wire [CELL_DATA_WIDTH-1:0] read_data_fifo_dram_rdata;
    
    // read meta fifo
    wire read_meta_fifo_dram_wdata_valid;
    wire read_meta_fifo_dram_rdata_valid;
    reg read_meta_fifo_dram_rdata_rd;
    wire [CELL_DATA_WIDTH-1:0] read_meta_fifo_dram_rdata;

    // read data out
    reg [DRAM_READ_META_WIDTH-1:0] read_meta_reg;
    reg [CELL_DATA_WIDTH-1:0] read_data_reg;
    reg read_data_valid_reg;
    reg read_meta_valid_reg;
    wire read_data_rd;

    // start signal
    wire scheduler_running;
    wire wbuffer_running;

    always @(posedge clk) begin
        if (~rst_n) begin
            running <= #TCQ 0;
        end
        else begin
            running <= #TCQ wbuffer_running &
                scheduler_running;
        end
    end 

    // debug
    // assign d_wbuffer_running = wbuffer_running;
    // assign d_dram_write_running = dram_write_running;
    // assign d_dram_read_running = dram_read_running;
    // assign d_wbuffer_read_running = wbuffer_read_running;
    // assign d_read_data_dram_running = read_data_dram_running;
    // assign d_read_meta_dram_running = read_meta_dram_running;
    // assign d_scheduler_running = scheduler_running;
    // assign d_wbuffer_read_en = wbuffer_read_en;
    // assign d_wbuffer_read_addr = wbuffer_read_addr;
    // assign d_rdata_wbuffer_rd = rdata_from_wbuffer_rd;

    assign req_out = {req_dram_addr, req_type};

    // dram enqueue
    assign dram_enqueue = wdata_valid && wdata_rd && last_write_cell_reg;

    // wbuffer read req enqueue
    assign wbuffer_read_req_fifo_wdata = {req_wbuffer_addr, last_write_cell};
    assign wbuffer_read_req_fifo_wdata_valid = req_valid & req_type & req_rd;

    // wbuffer read req dequeue
    assign {wbuffer_read_addr, wbuffer_read_last_cell} = wbuffer_read_req_fifo_rdata;
    assign wbuffer_read_req_fifo_rdata_rd = wbuffer_read_rd;

    // wbuffer read data
    assign wdata_out = wbuffer_read_data;
    assign wbuffer_read_rd = wdata_valid ? wdata_rd : 1'b1; 
    assign wbuffer_read_en = wbuffer_read_req_fifo_rdata_valid & wbuffer_read_rd;

    // credits
    assign increase_wbuffer_credit = wbuffer_read_en;

    // read meta data enqueue
    assign read_meta_fifo_dram_wdata_valid = req_valid & (~req_type) & req_rd;

    // rdata out
    assign rdata_out_valid = read_data_valid_reg & read_meta_valid_reg;
    assign read_data_rd = rdata_out_rd & rdata_out_valid;
    assign rdata_out = read_data_reg;
    assign read_meta_out = read_meta_reg;
    
    always @(*) begin
        if (~read_data_valid_reg) begin
            read_data_fifo_dram_rdata_rd = 1;
        end
        else begin
            read_data_fifo_dram_rdata_rd = read_data_rd;
        end

        if (~read_meta_valid_reg) begin
            read_meta_fifo_dram_rdata_rd = 1;
        end
        else begin
            read_meta_fifo_dram_rdata_rd = read_data_rd;
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            read_meta_valid_reg <= #TCQ 0;
            read_data_valid_reg <= #TCQ 0;
        end
        else begin
            if (read_data_fifo_dram_rdata_rd) begin
                if (read_data_fifo_dram_rdata_valid) begin
                    read_data_valid_reg <= #TCQ 1;
                    read_data_reg <= #TCQ read_data_fifo_dram_rdata;
                end
                else begin
                    read_data_valid_reg <= #TCQ 0;
                end
            end

            if (read_meta_fifo_dram_rdata_rd) begin
                if (read_meta_fifo_dram_rdata_valid) begin
                    read_meta_valid_reg <= #TCQ 1;
                    read_meta_reg <= #TCQ read_meta_fifo_dram_rdata;
                end
                else begin
                    read_meta_valid_reg <= #TCQ 0;
                end
            end
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            wdata_valid <= #TCQ 0;
            last_write_cell_reg <= #TCQ 0;
        end
        else begin
            if (wdata_rd) begin
                if (wbuffer_read_en) begin
                    wdata_valid <= #TCQ 1;
                    last_write_cell_reg <= #TCQ wbuffer_read_last_cell;
                end
                else begin
                    wdata_valid <= #TCQ 0;
                    last_write_cell_reg <= #TCQ 0;
                end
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
        .DEPTH(DRAM_WRITE_REQ_FIFO_DEPTH),
        .TCQ(TCQ)
    ) fwft_fifo_wbuffer_read_req_i (
        .clk(clk),
        .rst_n(rst_n),
        .wdata_valid(wbuffer_read_req_fifo_wdata_valid),
        .wdata(wbuffer_read_req_fifo_wdata),
        .wdata_rd(),
        .rdata_rd(wbuffer_read_req_fifo_rdata_rd),
        .rdata(wbuffer_read_req_fifo_rdata),
        .rdata_valid(wbuffer_read_req_fifo_rdata_valid)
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
        .wdata_rd(),
        .rdata_rd(wreq_rd),
        .rdata(wreq),
        .rdata_valid(wreq_valid)
    );

    fwft_fifo #(
        .DATA_WIDTH(DRAM_READ_REQ_WIDTH),
        .DEPTH(DRAM_READ_REQ_FIFO_DEPTH),
        .TCQ(TCQ)
    ) fwft_fifo_dram_read_req_i (
        .clk(clk),
        .rst_n(rst_n),
        .wdata_valid(rd_en),
        .wdata({rd_prefetch_addr, rd_cell_id, rd_dram_addr}),
        .wdata_rd(),
        .rdata_rd(rreq_rd),
        .rdata(rreq),
        .rdata_valid(rreq_valid)
    );

    read_first_scheduler #(
        .WBUFFER_ADDR_WIDTH(WBUFFER_ADDR_WIDTH),
        .HBM_ADDR_WIDTH_PER_AXI_PORT(HBM_ADDR_WIDTH_PER_AXI_PORT),
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .CELL_ID_WIDTH(CELL_ID_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .BATCH_SIZE(BATCH_SIZE),
        .TCQ(TCQ)
    ) read_first_scheduler_i (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // read req
        .read_req_in(rreq),
        .read_req_valid(rreq_valid),
        .read_req_rd(rreq_rd),
        // write req
        .write_req_in(wreq),
        .write_req_valid(wreq_valid),
        .write_req_rd(wreq_rd),
        // req out
        .wbuffer_addr(req_wbuffer_addr),
        .dram_addr(req_dram_addr),
        .last_write_cell(last_write_cell),
        .read_meta_out(req_read_meta),
        .req_valid(req_valid),
        .req_type(req_type),
        .req_out_rd(req_rd),
        // start signal
        .running(scheduler_running)
    );

    fwft_fifo #(
        .DATA_WIDTH(CELL_DATA_WIDTH),
        .DEPTH(RBUFFER_FIFO_DEPTH),
        .TCQ(TCQ)
    ) fwft_fifo_dram_read_data_dram_i (
        .clk(clk),
        .rst_n(rst_n),
        .wdata_valid(rdata_in_valid),
        .wdata(rdata_in),
        .wdata_rd(rdata_in_rd),
        .rdata_rd(read_data_fifo_dram_rdata_rd),
        .rdata(read_data_fifo_dram_rdata),
        .rdata_valid(read_data_fifo_dram_rdata_valid)
    );

    fwft_fifo #(
        .DATA_WIDTH(DRAM_READ_META_WIDTH),
        .DEPTH(DRAM_READ_REQ_FIFO_DEPTH),
        .TCQ(TCQ)
    ) fwft_fifo_dram_read_meta_dram_i (
        .clk(clk),
        .rst_n(rst_n),
        .wdata_valid(read_meta_fifo_dram_wdata_valid),
        .wdata(req_read_meta),
        .wdata_rd(),
        .rdata_rd(read_meta_fifo_dram_rdata_rd),
        .rdata(read_meta_fifo_dram_rdata),
        .rdata_valid(read_meta_fifo_dram_rdata_valid)
    );

endmodule
