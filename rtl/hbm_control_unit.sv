`timescale 1ns / 1ps

module hbm_control_unit #(
    parameter TXN_DATA_WIDTH = 2048,
    parameter HBM_DATA_WIDTH = 256,
    parameter CELL_WBUFFER_ADDR_WIDTH = 6,
    parameter CELL_PREFETCH_ADDR_WIDTH = 8,
    parameter CELL_HBM_ADDR_WIDTH = 23,
    parameter CELL_RBUFFER_ADDR_WIDTH = 5,
    parameter PD_ID_WIDTH = 18,
    parameter CELL_ID_WIDTH = 64,
    parameter REQ_TYPE_WIDTH = 1,
    parameter BURST_LENGTH = 4,
    localparam REQ_WIDTH = CELL_HBM_ADDR_WIDTH + REQ_TYPE_WIDTH + BURST_LENGTH,
    localparam READ_META_WIDTH = CELL_PREFETCH_ADDR_WIDTH + CELL_ID_WIDTH,
    parameter TCQ
)(
    // clock and reset
    input clk,
    input rst_n,
    // write request
    input [TXN_DATA_WIDTH-1:0] wdata_in,
    input wr_en,
    input [PD_ID_WIDTH-1:0] wr_pd_id,
    input [CELL_HBM_ADDR_WIDTH-1:0] wr_hbm_addr,
    output [CELL_WBUFFER_ADDR_WIDTH-1:0] next_wbuffer_addr,
    output [CELL_WBUFFER_ADDR_WIDTH:0] allocated_wbuffer_cells,
    // read request
    input rd_en,
    input [CELL_ID_WIDTH-1:0] rd_id,
    input [CELL_PREFETCH_ADDR_WIDTH-1:0] rd_prefetch_addr,
    input [CELL_WBUFFER_ADDR_WIDTH-1:0] rd_wbuffer_addr,
    input [PD_ID_WIDTH-1:0] rd_pd_id,
    input [CELL_HBM_ADDR_WIDTH-1:0] rd_hbm_addr,
    // cell read to switch
    output [TXN_DATA_WIDTH-1:0] rdata_out,
    output [READ_META_WIDTH-1:0] read_meta_out,
    output rdata_out_valid,
    input rdata_out_rd,
    // data read from dram
    input [TXN_DATA_WIDTH-1:0] rdata_in,
    input rdata_in_valid,
    output rdata_in_rd,
    // data write to dram
    output [TXN_DATA_WIDTH-1:0] wdata_out,
    output reg wdata_valid,
    input wdata_rd,
    // request to dram
    output [REQ_WIDTH-1:0] req_out,
    output reg req_valid,
    input req_rd
    );

    localparam WRITE_REQ_WIDTH = CELL_HBM_ADDR_WIDTH + CELL_WBUFFER_ADDR_WIDTH + PD_ID_WIDTH;
    localparam READ_REQ_WIDTH = READ_META_WIDTH + CELL_HBM_ADDR_WIDTH + CELL_WBUFFER_ADDR_WIDTH + PD_ID_WIDTH;
    localparam WBUFFER_SIZE = 1 << CELL_WBUFFER_ADDR_WIDTH;
    localparam WBUFFER_READ_REQ_WIDTH = CELL_WBUFFER_ADDR_WIDTH + REQ_TYPE_WIDTH;

    localparam REQ_READ = 0;
    localparam REQ_WRITE = 1;
    
    wire [BURST_LENGTH-1:0] burst_len = (TXN_DATA_WIDTH / HBM_DATA_WIDTH) - 1;
    
    // req sched out
    wire [CELL_HBM_ADDR_WIDTH-1:0] req_hbm_addr;
    wire [CELL_WBUFFER_ADDR_WIDTH-1:0] req_wbuffer_addr;
    wire req_type;
    wire [READ_META_WIDTH-1:0] req_read_meta;

    // wbuffer map
    reg wbuffer_valid_map [0:WBUFFER_SIZE-1];
    reg [PD_ID_WIDTH-1:0] wbuffer_pd_id_map [0:WBUFFER_SIZE-1];

    // wbuffer read req
    wire [WBUFFER_READ_REQ_WIDTH-1:0] wbuffer_read_req_fifo_din;
    wire wbuffer_read_req_fifo_wr_en;
    wire wbuffer_read_req_fifo_full;
    wire [WBUFFER_READ_REQ_WIDTH-1:0] wbuffer_read_req_fifo_dout;
    wire wbuffer_read_req_fifo_rd_en;
    wire wbuffer_read_req_fifo_empty;

    // wbuffer read port
    wire [TXN_DATA_WIDTH-1:0] wbuffer_read_data;
    wire write_to_hbm;
    wire [CELL_WBUFFER_ADDR_WIDTH-1:0] wbuffer_read_addr;
    wire wbuffer_read_en;

    // write req
    wire [WRITE_REQ_WIDTH-1:0] wreq_in;
    wire [WRITE_REQ_WIDTH-1:0] wreq_out;
    wire wreq_fifo_empty;
    wire wreq_rd;
    wire wreq_fifo_full;

    // read req
    wire [READ_REQ_WIDTH-1:0] rreq_in;
    wire [READ_REQ_WIDTH-1:0] rreq_out;
    wire rreq_fifo_empty;
    wire rreq_rd;
    wire rreq_fifo_full;

    // read data fifo
    wire [TXN_DATA_WIDTH-1:0] read_data_fifo_wbuffer_dout;
    wire [TXN_DATA_WIDTH-1:0] read_data_fifo_wbuffer_din;
    reg read_data_fifo_wbuffer_wr_en;
    wire read_data_fifo_wbuffer_rd_en;
    wire read_data_fifo_wbuffer_empty;
    wire read_data_fifo_wbuffer_full;

    wire [TXN_DATA_WIDTH-1:0] read_data_fifo_dram_dout;
    wire [TXN_DATA_WIDTH-1:0] read_data_fifo_dram_din;
    wire read_data_fifo_dram_wr_en;
    wire read_data_fifo_dram_rd_en;
    wire read_data_fifo_dram_empty;
    wire read_data_fifo_dram_full;

    // read meta fifo
    wire [READ_META_WIDTH-1:0] read_meta_fifo_wbuffer_dout;
    wire [READ_META_WIDTH-1:0] read_meta_fifo_wbuffer_din;
    wire read_meta_fifo_wbuffer_wr_en;
    wire read_meta_fifo_wbuffer_rd_en;
    wire read_meta_fifo_wbuffer_empty;
    wire read_meta_fifo_wbuffer_full;

    wire [READ_META_WIDTH-1:0] read_meta_fifo_dram_dout;
    wire [READ_META_WIDTH-1:0] read_meta_fifo_dram_din;
    wire read_meta_fifo_dram_wr_en;
    wire read_meta_fifo_dram_rd_en;
    wire read_meta_fifo_dram_empty;
    wire read_meta_fifo_dram_full;

    // cell arbitrator
    wire rdata_from_wbuffer_valid;
    wire rdata_from_wbuffer_rd;

    wire rdata_from_dram_valid;
    wire rdata_from_dram_rd;

    assign req_out = {req_hbm_addr, req_type, burst_len};

    assign rreq_in = {rd_prefetch_addr, rd_id, rd_hbm_addr, rd_wbuffer_addr, rd_pd_id};
    assign wreq_in = {wr_hbm_addr, next_wbuffer_addr, wr_pd_id};

    assign wbuffer_read_req_fifo_din = {req_wbuffer_addr, req_type};
    
    assign write_to_dram = wbuffer_read_req_fifo_dout[0];
    assign wbuffer_read_addr = wbuffer_read_req_fifo_dout[WBUFFER_READ_REQ_WIDTH-1:1];

    assign wbuffer_read_rd = (req_type == REQ_READ) ? (~read_data_fifo_wbuffer_full) : (wdata_rd); 

    assign wbuffer_read_en = (~wbuffer_read_req_fifo_empty) & wbuffer_read_rd;
    assign wbuffer_read_req_fifo_rd_en = wbuffer_read_rd;

    assign wdata_out = wbuffer_read_data;

    assign read_meta_fifo_wbuffer_wr_en
        = req_valid & (~req_type) & req_rd & wbuffer_read_req_fifo_wr_en & (~wbuffer_read_req_fifo_full);
    assign read_meta_fifo_dram_wr_en = req_valid & (~req_type) & req_rd;

    assign read_meta_fifo_wbuffer_din = req_read_meta;
    assign read_meta_fifo_dram_din = req_read_meta;

    assign rdata_from_wbuffer_valid = (~read_data_fifo_wbuffer_empty) & (~read_meta_fifo_wbuffer_empty);
    assign rdata_from_dram_valid = (~read_data_fifo_dram_empty) & (~read_meta_fifo_dram_empty);

    assign read_meta_fifo_wbuffer_rd_en = rdata_from_wbuffer_rd;
    assign read_data_fifo_wbuffer_rd_en = rdata_from_wbuffer_rd;

    assign read_meta_fifo_dram_rd_en = rdata_from_dram_rd;
    assign read_data_fifo_dram_rd_en = rdata_from_dram_rd;

    assign read_data_fifo_wbuffer_din = wbuffer_read_data;

    assign rdata_in_rd = ~read_data_fifo_dram_full;
    assign read_data_fifo_dram_wr_en = rdata_in_valid;
    assign read_data_fifo_dram_din = rdata_in;
    
    always @(posedge clk) begin
        if (~rst_n) begin
            wdata_valid <= #TCQ 0;
            read_data_fifo_wbuffer_wr_en <= #TCQ 0;
        end
        else begin
            if (wbuffer_read_en) begin
                if (req_type) begin
                    wdata_valid <= #TCQ 1;
                end
                else begin
                    read_data_fifo_wbuffer_wr_en <= #TCQ 0;
                end
            end
            else begin
                wdata_valid <= #TCQ 0;
                read_data_fifo_wbuffer_wr_en <= #TCQ 0;
            end
        end
    end

    integer i;
    always @(posedge clk) begin
        if (~rst_n) begin
            for (i = 0; i < WBUFFER_SIZE; i++) begin
                wbuffer_valid_map[i] <= #TCQ 0;
                wbuffer_pd_id_map[i] <= #TCQ 0;
            end
        end
        begin
            if (wr_en) begin
                wbuffer_valid_map[next_wbuffer_addr] <= #TCQ 1;
                wbuffer_pd_id_map[next_wbuffer_addr] <= #TCQ wr_pd_id;
            end
            if (wbuffer_read_req_fifo_wr_en) begin
                wbuffer_valid_map[req_wbuffer_addr] <= #TCQ 0;
            end
        end
    end

    wbuffer #(
        .DATA_WIDTH(TXN_DATA_WIDTH),
        .ADDR_WIDTH(CELL_WBUFFER_ADDR_WIDTH),
        .TCQ(TCQ)
    ) wbuffer_i (
        .clk(clk),
        .rst_n(rst_n),
        .rd_en(wbuffer_read_en),
        .r_addr(wbuffer_read_addr),
        .r_data(wbuffer_read_data),
        .wr_en(wr_en),
        .w_data(wdata_in),
        .w_addr(next_wbuffer_addr),
        .next_free_addr(next_wbuffer_addr),
        .alloc_en(wr_en),
        .return_addr(wbuffer_read_addr),
        .free_en(wbuffer_read_en),
        .allocated_wbuffer_cells(allocated_wbuffer_cells)
    );

    wbuffer_read_req_fifo #(
        .CELL_WBUFFER_ADDR_WIDTH(CELL_WBUFFER_ADDR_WIDTH),
        .REQ_TYPE_WIDTH(REQ_TYPE_WIDTH),
        .TCQ(TCQ)
    ) wbuffer_read_req_fifo_i (
        .clk(clk),
        .rst_n(rst_n),
        .wr_en(wbuffer_read_req_fifo_wr_en),
        .din(wbuffer_read_req_fifo_din),
        .full(wbuffer_read_req_fifo_full),
        .rd_en(wbuffer_read_req_fifo_rd_en),
        .dout(wbuffer_read_req_fifo_dout),
        .empty(wbuffer_read_req_fifo_empty)
    );

    hbm_write_req_fifo #(
        .CELL_WBUFFER_ADDR_WIDTH(CELL_WBUFFER_ADDR_WIDTH),
        .PD_ID_WIDTH(PD_ID_WIDTH),
        .TCQ(TCQ)
    ) hbm_write_req_fifo_i (
        .clk(clk),
        .rst_n(rst_n),
        .wr_en(wr_en),
        .din(wreq_in),
        .full(wreq_fifo_full),
        .rd_en(wreq_rd),
        .dout(wreq_out),
        .empty(wreq_fifo_empty)
    );

    hbm_read_req_fifo #(
        .CELL_WBUFFER_ADDR_WIDTH(CELL_WBUFFER_ADDR_WIDTH),
        .PD_ID_WIDTH(PD_ID_WIDTH),
        .TCQ(TCQ)
    ) hbm_read_req_fifo_i (
        .clk(clk),
        .rst_n(rst_n),
        .wr_en(rd_en),
        .din(rreq_in),
        .full(rreq_fifo_full),
        .rd_en(rreq_rd),
        .dout(rreq_out),
        .empty(rreq_fifo_empty)
    );

    read_first_scheduler #(
        .CELL_WBUFFER_ADDR_WIDTH(CELL_WBUFFER_ADDR_WIDTH),
        .CELL_HBM_ADDR_WIDTH(CELL_HBM_ADDR_WIDTH),
        .CELL_PREFETCH_ADDR_WIDTH(CELL_PREFETCH_ADDR_WIDTH),
        .CELL_ID_WIDTH(CELL_ID_WIDTH),
        .PD_ID_WIDTH(PD_ID_WIDTH),
        .TCQ(TCQ)
    ) read_first_scheduler (
        .clk(clk),
        .rst_n(rst_n),
        .read_req_in(rreq_out),
        .read_req_valid(~rreq_fifo_empty),
        .read_req_rd(rreq_rd),
        .write_req_in(wreq_out),
        .write_req_valid(~wreq_fifo_empty),
        .write_req_rd(wreq_rd),
        .wbuffer_addr(req_wbuffer_addr),
        .hbm_addr(req_hbm_addr),
        .req_valid(req_valid),
        .req_type(req_type),
        .req_out_rd(req_rd),
        .wbuffer_read(wbuffer_read_req_fifo_wr_en),
        .wbuffer_read_rd(~wbuffer_read_req_fifo_full),
        .read_meta_out(req_read_meta),
        .read_meta_wbuffer_rd(~read_meta_fifo_wbuffer_full),
        .read_meta_dram_rd(~read_meta_fifo_dram_full),
        .wbuffer_valid_map(wbuffer_valid_map),
        .wbuffer_pd_id_map(wbuffer_pd_id_map)
    );

    hbm_read_data_fifo #(
        .TXN_DATA_WIDTH(TXN_DATA_WIDTH),
        .CELL_RBUFFER_ADDR_WIDTH(CELL_RBUFFER_ADDR_WIDTH),
        .TCQ(TCQ)
    ) hbm_read_data_fifo_wbuffer_i (
        .clk(clk),
        .rst_n(rst_n),
        .wr_en(read_data_fifo_wbuffer_wr_en),
        .din(read_data_fifo_wbuffer_din),
        .full(read_data_fifo_wbuffer_full),
        .rd_en(read_data_fifo_wbuffer_rd_en),
        .dout(read_data_fifo_wbuffer_dout),
        .empty(read_data_fifo_wbuffer_empty)
    );

    hbm_read_data_fifo #(
        .TXN_DATA_WIDTH(TXN_DATA_WIDTH),
        .CELL_RBUFFER_ADDR_WIDTH(CELL_RBUFFER_ADDR_WIDTH),
        .TCQ(TCQ)
    ) hbm_read_data_fifo_dram_i (
        .clk(clk),
        .rst_n(rst_n),
        .wr_en(read_data_fifo_dram_wr_en),
        .din(read_data_fifo_dram_din),
        .full(read_data_fifo_dram_full),
        .rd_en(read_data_fifo_dram_rd_en),
        .dout(read_data_fifo_dram_dout),
        .empty(read_data_fifo_dram_empty)
    );

    hbm_read_meta_fifo #(
        .CELL_PREFETCH_ADDR_WIDTH(CELL_PREFETCH_ADDR_WIDTH),
        .CELL_ID_WIDTH(CELL_ID_WIDTH),
        .TCQ(TCQ)
    ) hbm_read_meta_fifo_wbuffer_i (
        .clk(clk),
        .rst_n(rst_n),
        .wr_en(read_meta_fifo_wbuffer_wr_en),
        .din(read_meta_fifo_wbuffer_din),
        .full(read_meta_fifo_wbuffer_full),
        .rd_en(read_meta_fifo_wbuffer_rd_en),
        .dout(read_meta_fifo_wbuffer_dout),
        .empty(read_meta_fifo_wbuffer_empty)
    );

    hbm_read_meta_fifo #(
        .CELL_PREFETCH_ADDR_WIDTH(CELL_PREFETCH_ADDR_WIDTH),
        .CELL_ID_WIDTH(CELL_ID_WIDTH),
        .TCQ(TCQ)
    ) hbm_read_meta_fifo_dram_i (
        .clk(clk),
        .rst_n(rst_n),
        .wr_en(read_meta_fifo_dram_wr_en),
        .din(read_meta_fifo_dram_din),
        .full(read_meta_fifo_dram_full),
        .rd_en(read_meta_fifo_dram_rd_en),
        .dout(read_meta_fifo_dram_dout),
        .empty(read_meta_fifo_dram_empty)
    );

    cell_arbitrator #(
        .DATA_WIDTH(TXN_DATA_WIDTH),
        .CELL_PREFETCH_ADDR_WIDTH(CELL_PREFETCH_ADDR_WIDTH),
        .CELL_ID_WIDTH(CELL_ID_WIDTH),
        .TCQ(TCQ)
    ) cell_arbitrator_i (
        .clk(clk),
        .rst_n(rst_n),
        .rdata_in_0(read_data_fifo_wbuffer_dout),
        .read_meta_in_0(read_meta_fifo_wbuffer_dout),
        .rdata_valid_in_0(rdata_from_wbuffer_valid),
        .rdata_rd_in_0(rdata_from_wbuffer_rd),
        .rdata_in_1(read_data_fifo_dram_dout),
        .read_meta_in_1(read_meta_fifo_dram_dout),
        .rdata_valid_in_1(rdata_from_dram_valid),
        .rdata_rd_in_1(rdata_from_dram_rd),
        .rdata_out(rdata_out),
        .read_meta_out(read_meta_out),
        .rdata_valid_out(rdata_out_valid),
        .rdata_rd_out(rdata_out_rd)
    );

endmodule
