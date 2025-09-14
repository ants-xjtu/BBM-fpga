`timescale 1ns / 1ps

module dram_control_unit_tb (

    );

    parameter CELL_DATA_WIDTH = 512;
    parameter HBM_DATA_WIDTH = 256;
    parameter WBUFFER_ADDR_WIDTH = 4;
    parameter PREFETCH_ADDR_WIDTH = 10;
    parameter HBM_ADDR_WIDTH_PER_AXI_PORT = 23;
    parameter DRAM_BUCKET_ADDR_WIDTH = 16;
    parameter CELL_ID_WIDTH = 64;
    parameter REQ_TYPE_WIDTH = 1;
    parameter BURST_LENGTH = 4;
    parameter BATCH_SIZE = 1;
    parameter RBUFFER_FIFO_DEPTH = 8;
    parameter DRAM_READ_REQ_FIFO_DEPTH = 8;
    parameter DRAM_WRITE_REQ_FIFO_DEPTH = 8;
    parameter WBUFFER_READ_REQ_FIFO_DEPTH = 8;

    localparam REQ_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + REQ_TYPE_WIDTH + BURST_LENGTH;
    localparam SRAM_READ_META_WIDTH = PREFETCH_ADDR_WIDTH + CELL_ID_WIDTH;
    localparam DRAM_READ_META_WIDTH = SRAM_READ_META_WIDTH + DRAM_BUCKET_ADDR_WIDTH;
    
    // clock and reset
    reg clk;
    reg rst_n;
    // write request
    reg [CELL_DATA_WIDTH-1:0] wdata_in;
    reg wr_en;
    wire [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] wr_dram_addr;
    wire [WBUFFER_ADDR_WIDTH-1:0] next_wbuffer_addr;
    wire wreq_in_rd;
    // read request
    reg rd_en;
    reg [CELL_ID_WIDTH-1:0] rd_cell_id;
    reg [PREFETCH_ADDR_WIDTH-1:0] rd_prefetch_addr;
    reg [WBUFFER_ADDR_WIDTH-1:0] rd_wbuffer_addr;
    wire [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] rd_dram_addr;
    wire rreq_in_rd;
    // data read to tx
    wire [CELL_DATA_WIDTH-1:0] rdata_out;
    wire [DRAM_READ_META_WIDTH-1:0] read_meta_out;
    wire rdata_out_valid;
    reg rdata_out_rd;
    // data read from dram
    reg [CELL_DATA_WIDTH-1:0] rdata_in;
    reg rdata_in_valid;
    wire rdata_in_rd;
    // data write to dram
    wire [CELL_DATA_WIDTH-1:0] wdata_out;
    wire wdata_valid;
    reg wdata_rd;
    // request to dram
    wire [REQ_WIDTH-1:0] req_out;
    wire req_valid;
    reg req_rd;
    // sram to dram credit
    wire increase_sram_to_dram_credit;
    wire increase_dram_read_to_tx_credit;
    // start signal
    wire running;

    // wire d_wbuffer_read_en;
    // wire [CELL_WBUFFER_ADDR_WIDTH-1:0] d_wbuffer_read_addr;
    // wire d_rdata_wbuffer_meta_valid;
    // wire d_rdata_wbuffer_data_valid;
    // wire d_rdata_wbuffer_rd;

    // wire d_dram_write_running;
    // wire d_dram_read_running;
    // wire d_wbuffer_read_running;
    // wire d_read_data_wbuffer_running;
    // wire d_read_meta_wbuffer_running;
    // wire d_read_data_dram_running;
    // wire d_read_meta_dram_running;
    // wire d_scheduler_running;
    // wire d_wbuffer_running;
    // wire d_dram_cell_arbitrator_running;
    // wire d_internal_running;

    wire [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] req_addr;
    wire req_type;
    wire [BURST_LENGTH-1:0] req_burst_len;

    assign req_addr = req_out[REQ_WIDTH-1:BURST_LENGTH+1];
    assign req_type = req_out[BURST_LENGTH];
    assign req_burst_len = req_out[BURST_LENGTH-1:0];

    reg [4:0] write_cnt;
    reg [4:0] read_cnt;
    reg [DRAM_BUCKET_ADDR_WIDTH-1:0] wr_dram_bucket;
    reg [DRAM_BUCKET_ADDR_WIDTH-1:0] rd_dram_bucket;

    assign wr_dram_addr = {wr_dram_bucket, write_cnt, 1'b0};
    assign rd_dram_addr = {rd_dram_bucket, read_cnt, 1'b0};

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
        .BATCH_SIZE(BATCH_SIZE),
        .RBUFFER_FIFO_DEPTH(RBUFFER_FIFO_DEPTH),
        .DRAM_READ_REQ_FIFO_DEPTH(DRAM_READ_REQ_FIFO_DEPTH),
        .DRAM_WRITE_REQ_FIFO_DEPTH(DRAM_WRITE_REQ_FIFO_DEPTH),
        .WBUFFER_READ_REQ_FIFO_DEPTH(WBUFFER_READ_REQ_FIFO_DEPTH)
    ) UUT (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // write request
        .wdata_in(wdata_in),
        .wr_en(wr_en),
        .wr_dram_addr(wr_dram_addr),
        .next_wbuffer_addr(next_wbuffer_addr),
        .wreq_in_rd(wreq_in_rd),
        // read request
        .rd_en(rd_en),
        .rd_cell_id(rd_cell_id),
        .rd_prefetch_addr(rd_prefetch_addr),
        .rd_wbuffer_addr(rd_wbuffer_addr),
        .rd_dram_addr(rd_dram_addr),
        .rreq_in_rd(rreq_in_rd),
        // data read to tx
        .rdata_out(rdata_out),
        .read_meta_out(read_meta_out),
        .rdata_out_valid(rdata_out_valid),
        .rdata_out_rd(rdata_out_rd),
        // data read from dram
        .rdata_in(rdata_in),
        .rdata_in_valid(rdata_in_valid),
        .rdata_in_rd(rdata_in_rd),
        // data write to dram
        .wdata_out(wdata_out),
        .wdata_valid(wdata_valid),
        .wdata_rd(wdata_rd),
        // request to dram
        .req_out(req_out),
        .req_valid(req_valid),
        .req_rd(req_rd),
        // sram to dram credit
        .increase_sram_to_dram_credit(increase_sram_to_dram_credit),
        .increase_dram_read_to_tx_credit(increase_dram_read_to_tx_credit),
        // start signal
        .running(running)
        // debug
        // .d_wbuffer_read_addr(d_wbuffer_read_addr),
        // .d_wbuffer_read_en(d_wbuffer_read_en),
        // .d_rdata_wbuffer_rd(d_rdata_wbuffer_rd),
        // .d_rdata_wbuffer_meta_valid(d_rdata_wbuffer_meta_valid),
        // .d_rdata_wbuffer_data_valid(d_rdata_wbuffer_data_valid)
        // .d_dram_write_running(d_dram_write_running),
        // .d_dram_read_running(d_dram_read_running),
        // .d_wbuffer_read_running(d_wbuffer_read_running),
        // .d_read_data_wbuffer_running(d_read_data_wbuffer_running),
        // .d_read_meta_wbuffer_running(d_read_meta_wbuffer_running),
        // .d_read_data_dram_running(d_read_data_dram_running),
        // .d_read_meta_dram_running(d_read_meta_dram_running),
        // .d_scheduler_running(d_scheduler_running),
        // .d_wbuffer_running(d_wbuffer_running),
        // .d_dram_cell_arbitrator_running(d_dram_cell_arbitrator_running),
        // .d_internal_running(d_internal_running) 
    );

    always begin
        clk = 1;
        #5;
        clk = 0;
        #5;
    end

    initial begin
        $dumpfile("dram_control_unit_tb.vcd");
        $dumpvars(0, dram_control_unit_tb);
    end

    initial begin
        rst_n = 0;
        req_rd = 0;
        wdata_rd = 0;
        rdata_in_valid = 0;
        rdata_out_rd = 0;
        wr_en = 0;
        rd_en = 0;
        read_cnt = 0;
        write_cnt = 0;
        rd_dram_bucket = 0;
        wr_dram_bucket = 0;

        #11
        rst_n = 1;
        req_rd = 1;
        wdata_rd = 1;
        rdata_out_rd = 1;

        #160
        wr_en = 1;
        write_cnt = 0;
        wr_dram_bucket = 100;
        wdata_in = 0;

        #10
        wr_dram_bucket += 1; // 101
        wdata_in += 100; // 100

        #10
        wr_dram_bucket += 1; // 102
        wdata_in += 100; // 200

        #10
        wr_dram_bucket += 1; // 103
        wdata_in += 100; // 300

        #10
        wr_en = 0;

        #10
        rd_en = 1;
        rd_cell_id = 0;
        rd_prefetch_addr = 0;
        read_cnt = 0;
        rd_dram_bucket = 100;
        rd_wbuffer_addr = 0;

        #10
        rd_cell_id += 1; // 1
        rd_prefetch_addr += 1; // 1
        rd_dram_bucket += 1; // 101
        rd_wbuffer_addr += 1; // 1

        #10
        rd_cell_id += 1; // 2
        rd_prefetch_addr += 1; // 2
        rd_dram_bucket += 1; // 102
        rd_wbuffer_addr += 1; // 2

        #10
        rd_cell_id += 1; // 3
        rd_prefetch_addr += 1; // 3
        rd_dram_bucket += 1; // 103
        rd_wbuffer_addr += 1; // 3

        #10
        rd_en = 0;

        #10
        wr_en = 1;
        wr_dram_bucket += 1; // 104
        wdata_in += 100; // 400

        rd_en = 1;
        rd_cell_id += 1; // 4
        rd_prefetch_addr += 1; // 4
        rd_dram_bucket += 1; // 104
        rd_wbuffer_addr += 1; // 4

        #10
        wr_dram_bucket += 1; // 105
        wdata_in += 100; // 500

        rd_cell_id += 1; // 5
        rd_prefetch_addr += 1; // 5
        rd_dram_bucket += 1; // 105
        rd_wbuffer_addr += 1; // 5

        #10
        wr_dram_bucket += 1; // 106
        wdata_in += 100; // 600

        rd_cell_id += 1; // 6
        rd_prefetch_addr += 1; // 6
        rd_dram_bucket += 1; // 106
        rd_wbuffer_addr += 1; // 6

        #10
        wr_dram_bucket += 1; // 107
        wdata_in += 100; // 700

        rd_cell_id += 1; // 7
        rd_prefetch_addr += 1; // 7
        rd_dram_bucket += 1; // 107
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

        #10;
        req_rd = 0;
        repeat (16) begin
            wr_en = 1;
            wr_dram_bucket += 1; 
            wdata_in += 100; 
            
            rd_en = 1;
            rd_cell_id += 1;
            rd_prefetch_addr += 1;
            rd_dram_bucket += 1;
            rd_wbuffer_addr += 1;

            #10;
        end

        wr_en = 0;
        rd_en = 0;
        req_rd = 1;

        #1000;
        $finish;
    end

endmodule
