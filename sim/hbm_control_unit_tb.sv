`timescale 1ns / 1ps

module hbm_control_unit_tb(

    );

    parameter TXN_DATA_WIDTH = 256;
    parameter HBM_DATA_WIDTH = 256;
    parameter CELL_WBUFFER_ADDR_WIDTH = 5;
    parameter CELL_PREFETCH_ADDR_WIDTH = 8;
    parameter CELL_HBM_ADDR_WIDTH = 23;
    parameter PD_ID_WIDTH = 18;
    parameter CELL_ID_WIDTH = 64;
    parameter REQ_TYPE_WIDTH = 1;
    parameter BURST_LENGTH = 4;
    parameter BATCH_SIZE = 1;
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
    wire wreq_in_rd;

    reg rd_en;
    reg [CELL_ID_WIDTH-1:0] rd_id;
    reg [CELL_PREFETCH_ADDR_WIDTH-1:0] rd_prefetch_addr;
    reg [CELL_WBUFFER_ADDR_WIDTH-1:0] rd_wbuffer_addr;
    reg [PD_ID_WIDTH-1:0] rd_pd_id;
    reg [CELL_HBM_ADDR_WIDTH-1:0] rd_hbm_addr;
    wire rreq_in_rd;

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

    // debug
    wire [CELL_HBM_ADDR_WIDTH-1:0] req_addr;
    wire req_type;
    wire [BURST_LENGTH-1:0] req_burst_len;

    wire d_wbuffer_read_en;
    wire [CELL_WBUFFER_ADDR_WIDTH-1:0] d_wbuffer_read_addr;
    wire d_rdata_wbuffer_meta_valid;
    wire d_rdata_wbuffer_data_valid;
    wire d_rdata_wbuffer_rd;

    assign req_addr = req_out[REQ_WIDTH-1:BURST_LENGTH+1];
    assign req_type = req_out[BURST_LENGTH];
    assign req_burst_len = req_out[BURST_LENGTH-1:0];

    hbm_control_unit #(
        .TXN_DATA_WIDTH(TXN_DATA_WIDTH),
        .HBM_DATA_WIDTH(HBM_DATA_WIDTH),
        .CELL_WBUFFER_ADDR_WIDTH(CELL_WBUFFER_ADDR_WIDTH),
        .CELL_HBM_ADDR_WIDTH(CELL_HBM_ADDR_WIDTH),
        .CELL_PREFETCH_ADDR_WIDTH(CELL_PREFETCH_ADDR_WIDTH),
        .PD_ID_WIDTH(PD_ID_WIDTH),
        .CELL_ID_WIDTH(CELL_ID_WIDTH),
        .REQ_TYPE_WIDTH(REQ_TYPE_WIDTH),
        .BURST_LENGTH(BURST_LENGTH),
        .BATCH_SIZE(BATCH_SIZE),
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
        .wreq_in_rd(wreq_in_rd),
        .rd_en(rd_en),
        .rd_id(rd_id),
        .rd_prefetch_addr(rd_prefetch_addr),
        .rd_wbuffer_addr(rd_wbuffer_addr),
        .rd_pd_id(rd_pd_id),
        .rd_hbm_addr(rd_hbm_addr),
        .rreq_in_rd(rreq_in_rd),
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
        .req_rd(req_rd),
        // debug
        .d_wbuffer_read_addr(d_wbuffer_read_addr),
        .d_wbuffer_read_en(d_wbuffer_read_en),
        .d_rdata_wbuffer_rd(d_rdata_wbuffer_rd),
        .d_rdata_wbuffer_meta_valid(d_rdata_wbuffer_meta_valid),
        .d_rdata_wbuffer_data_valid(d_rdata_wbuffer_data_valid)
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
        
        #10
        wr_en = 1;
        wr_pd_id = 100;
        wr_hbm_addr = 1024;
        wdata_in = 0;

        #10
        wr_pd_id += 1; // 101
        wr_hbm_addr += 256;
        wdata_in += 100; // 100

        #10
        wr_pd_id += 1; // 102
        wr_hbm_addr += 256;
        wdata_in += 100; // 200

        #10
        wr_pd_id += 1; // 103
        wr_hbm_addr += 256;
        wdata_in += 100; // 300

        #10
        wr_en = 0;

        #10
        rd_en = 1;
        rd_id = 0;
        rd_prefetch_addr = 0;
        rd_pd_id = 100;
        rd_hbm_addr = 1024;
        rd_wbuffer_addr = 0;

        #10
        rd_id += 1; // 1
        rd_prefetch_addr += 1; // 1
        rd_pd_id += 1; // 101
        rd_hbm_addr += 256; 
        rd_wbuffer_addr += 1; // 1

        #10
        rd_id += 1; // 2
        rd_prefetch_addr += 1; // 2
        rd_pd_id += 1; // 102
        rd_hbm_addr += 256; 
        rd_wbuffer_addr += 1; // 2

        #10
        rd_id += 1; // 3
        rd_prefetch_addr += 1; // 3
        rd_pd_id += 1; // 103
        rd_hbm_addr += 256;
        rd_wbuffer_addr += 1; // 3

        #10
        rd_en = 0;

        #10
        wr_en = 1;
        wr_pd_id += 1; // 104
        wr_hbm_addr += 256;
        wdata_in += 100; // 400

        rd_en = 1;
        rd_id += 1; // 4
        rd_prefetch_addr += 1; // 4
        rd_pd_id += 1; // 104
        rd_hbm_addr += 256;
        rd_wbuffer_addr += 1; // 4

        #10
        wr_pd_id += 1; // 105
        wr_hbm_addr += 256;
        wdata_in += 100; // 500

        rd_id += 1; // 5
        rd_prefetch_addr += 1; // 5
        rd_pd_id += 1; // 105
        rd_hbm_addr += 256;
        rd_wbuffer_addr += 1; // 5

        #10
        wr_pd_id += 1; // 106
        wr_hbm_addr += 256;
        wdata_in += 100; // 600

        rd_id += 1; // 6
        rd_prefetch_addr += 1; // 6
        rd_pd_id += 1; // 106
        rd_hbm_addr += 256;
        rd_wbuffer_addr += 1; // 6

        #10
        wr_pd_id += 1; // 107
        wr_hbm_addr += 256;
        wdata_in += 100; // 700

        rd_id += 1; // 7
        rd_prefetch_addr += 1; // 7
        rd_pd_id += 1; // 107
        rd_hbm_addr += 256;
        rd_wbuffer_addr += 1; // 7

        #10
        rd_en = 0;
        wr_en = 0;

        #10

        #10

        #10


        #10
        rdata_in_valid = 1;
        rdata_in = 0;

        #10
        rdata_in += 100; // 100

        #10
        rdata_in += 100; // 200

        #10
        rdata_in += 100; // 300

        #10
        rdata_in_valid = 0;

        #1000;
        $finish;
    end

endmodule
