`timescale 1ns / 1ps

module hbm_control_unit_tb(

    );

    parameter TXN_DATA_WIDTH = 2048;
    parameter HBM_DATA_WIDTH = 256;
    parameter CELL_WBUFFER_ADDR_WIDTH = 6;
    parameter CELL_PREFETCH_ADDR_WIDTH = 8;
    parameter CELL_HBM_ADDR_WIDTH = 23;
    parameter CELL_RBUFFER_ADDR_WIDTH = 5;
    parameter PD_ID_WIDTH = 18;
    parameter CELL_ID_WIDTH = 64;
    parameter REQ_TYPE_WIDTH = 1;
    parameter BURST_LENGTH = 4;
    parameter TCQ = 1;

    localparam REQ_WIDTH = CELL_HBM_ADDR_WIDTH + REQ_TYPE_WIDTH + BURST_LENGTH;
    localparam READ_META_WIDTH = CELL_PREFETCH_ADDR_WIDTH + CELL_ID_WIDTH;
    
    reg clk;
    reg rst_n;
    
    reg [TXN_DATA_WIDTH-1:0] wdata_in;
    reg wr_en;
    reg [PD_ID_WIDTH-1:0] wr_pd_id;
    reg [CELL_HBM_ADDR_WIDTH-1:0] wr_hbm_addr;    
    wire [CELL_WBUFFER_ADDR_WIDTH-1:0] next_wbuffer_addr;
    wire [CELL_WBUFFER_ADDR_WIDTH:0] allocated_wbuffer_cells;

    reg rd_en;
    reg [CELL_ID_WIDTH-1:0] rd_id;
    reg [CELL_PREFETCH_ADDR_WIDTH-1:0] rd_prefetch_addr;
    reg [CELL_WBUFFER_ADDR_WIDTH-1:0] rd_wbuffer_addr;
    reg [PD_ID_WIDTH-1:0] rd_pd_id;
    reg [CELL_HBM_ADDR_WIDTH-1:0] rd_hbm_addr;

    wire [TXN_DATA_WIDTH-1:0] rdata_out;
    wire [READ_META_WIDTH-1:0] read_meta_out;
    wire rdata_out_valid;
    reg rdata_out_rd;

    reg [TXN_DATA_WIDTH-1:0] rdata_in;
    reg rdata_in_valid;
    wire rdata_in_rd;

    wire [TXN_DATA_WIDTH-1:0] wdata_out;
    wire wdata_valid;
    reg wdata_rd;

    wire [REQ_WIDTH-1:0] req_out;
    wire req_valid;
    reg req_rd;

    hbm_control_unit #(
        .TXN_DATA_WIDTH(TXN_DATA_WIDTH),
        .HBM_DATA_WIDTH(HBM_DATA_WIDTH),
        .CELL_WBUFFER_ADDR_WIDTH(CELL_WBUFFER_ADDR_WIDTH),
        .CELL_HBM_ADDR_WIDTH(CELL_HBM_ADDR_WIDTH),
        .CELL_PREFETCH_ADDR_WIDTH(CELL_PREFETCH_ADDR_WIDTH),
        .CELL_RBUFFER_ADDR_WIDTH(CELL_RBUFFER_ADDR_WIDTH),
        .PD_ID_WIDTH(PD_ID_WIDTH),
        .CELL_ID_WIDTH(CELL_ID_WIDTH),
        .REQ_TYPE_WIDTH(REQ_TYPE_WIDTH),
        .BURST_LENGTH(BURST_LENGTH),
        .TCQ(TCQ)
    ) UUT (
        .clk(clk),
        .rst_n(rst_n),
        .wdata_in(wdata_in),
        .wr_en(wr_en),
        .wr_pd_id(wr_pd_id),
        .wr_hbm_addr(wr_hbm_addr),
        .next_wbuffer_addr(next_wbuffer_addr),
        .allocated_wbuffer_cells(allocated_wbuffer_cells),
        .rd_en(rd_en),
        .rd_id(rd_id),
        .rd_prefetch_addr(rd_prefetch_addr),
        .rd_wbuffer_addr(rd_wbuffer_addr),
        .rd_pd_id(rd_pd_id),
        .rd_hbm_addr(rd_hbm_addr),
        .rdata_out(rdata_out),
        .read_meta_out(read_meta_out),
        .rdata_out_valid(rdata_out_valid),
        .rdata_out_rd(rdata_out_rd),
        .rdata_in(rdata_in),
        .rdata_in_valid(rdata_in_valid),
        .rdata_in_rd(rdata_in_rd),
        .wdata_out(wdata_out),
        .wdata_valid(wdata_valid),
        .wdata_rd(wdata_rd),
        .req_out(req_out),
        .req_valid(req_valid),
        .req_rd(req_rd)
    );

    always begin
        clk = 1;
        #5;
        clk = 0;
        #5;
    end

    initial begin
        $dumpfile("hbm_control_unit_tb.vcd");
        $dumpvars(0, hbm_control_unit_tb);
    end

    initial begin
        rst_n = 0;
        req_rd = 0;
        wdata_rd = 0;
        rdata_in_valid = 0;
        rdata_out_rd = 0;
        wr_en = 0;
        rd_en = 0;

        #11
        rst_n = 1;
        req_rd = 1;
        wdata_rd = 1;
        rdata_out_rd = 1;
        
        $finish;
    end

endmodule
