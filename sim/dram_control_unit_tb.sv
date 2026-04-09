`timescale 1ns / 1ps

module dram_control_unit_tb (

    );

    parameter CELL_DATA_WIDTH = 8;
    parameter CELL_NUM_WIDTH = 5;
    parameter WBUFFER_ADDR_WIDTH = 3;
    parameter PREFETCH_ADDR_WIDTH = 8;
    parameter HBM_ADDR_WIDTH_PER_AXI_PORT = 23;
    parameter DRAM_BUCKET_ADDR_WIDTH = 8;
    parameter BATCH_SIZE = 4;
    parameter RBUFFER_FIFO_DEPTH = 8;
    parameter DRAM_READ_REQ_FIFO_DEPTH = 8;

    localparam REQ_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + 1;
    localparam SRAM_READ_META_WIDTH = PREFETCH_ADDR_WIDTH;
    localparam DRAM_READ_META_WIDTH = SRAM_READ_META_WIDTH + DRAM_BUCKET_ADDR_WIDTH;
    
    // clock and reset
    reg clk;
    reg rst_n;
    // wbuffer alloc
    wire [WBUFFER_ADDR_WIDTH-1:0] next_wbuffer_addr;
    reg alloc_wbuffer;
    // write request
    reg [CELL_DATA_WIDTH-1:0] wdata_in;
    reg wr_en;
    wire [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] wr_dram_addr;
    reg [WBUFFER_ADDR_WIDTH-1:0] wr_wbuffer_addr;
    // read request
    reg rd_en;
    reg [PREFETCH_ADDR_WIDTH-1:0] rd_prefetch_addr;
    wire [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] rd_dram_addr;
    reg [WBUFFER_ADDR_WIDTH-1:0] rd_wbuffer_addr;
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
    wire increase_wbuffer_credit;
    // start signal
    wire running;
    // debug
    wire [WBUFFER_ADDR_WIDTH-1:0] d_next_wbuffer_addr;
    wire [WBUFFER_ADDR_WIDTH-1:0] d_wbuffer_read_addr;
    wire d_wbuffer_hit;
    wire [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] d_tag_lhs;
    wire d_tag_lhs_valid;
    wire [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] d_tag_rhs;
    wire d_tag_rhs_valid;
    wire [WBUFFER_ADDR_WIDTH-1:0] d_sched_wbuffer_addr;
    wire d_req_sched_valid;
    wire d_wbuffer_read_en;
    wire d_req_sched_type;

    // request out
    wire [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] req_addr;
    wire req_type;

    assign {req_addr, req_type} = req_out;

    // dram addr
    reg [4:0] write_cnt;
    reg [4:0] read_cnt;
    reg [DRAM_BUCKET_ADDR_WIDTH-1:0] wr_dram_bucket;
    reg [DRAM_BUCKET_ADDR_WIDTH-1:0] rd_dram_bucket;

    assign wr_dram_addr = {wr_dram_bucket, write_cnt, 1'b0};
    assign rd_dram_addr = {rd_dram_bucket, read_cnt, 1'b0};

    dram_control_unit #(
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .WBUFFER_ADDR_WIDTH(WBUFFER_ADDR_WIDTH),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .HBM_ADDR_WIDTH_PER_AXI_PORT(HBM_ADDR_WIDTH_PER_AXI_PORT),
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .BATCH_SIZE(BATCH_SIZE),
        .RBUFFER_FIFO_DEPTH(RBUFFER_FIFO_DEPTH),
        .DRAM_READ_REQ_FIFO_DEPTH(DRAM_READ_REQ_FIFO_DEPTH)
    ) UUT (
        // debug
        .d_next_wbuffer_addr(d_next_wbuffer_addr),
        .d_wbuffer_read_addr(d_wbuffer_read_addr),
        .d_wbuffer_hit(d_wbuffer_hit),
        .d_tag_lhs(d_tag_lhs),
        .d_tag_lhs_valid(d_tag_lhs_valid),
        .d_tag_rhs(d_tag_rhs),
        .d_tag_rhs_valid(d_tag_rhs_valid),
        .d_sched_wbuffer_addr(d_sched_wbuffer_addr),
        .d_req_sched_valid(d_req_sched_valid),
        .d_wbuffer_read_en(d_wbuffer_read_en),
        .d_req_sched_type(d_req_sched_type),
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // wbuffer alloc
        .next_wbuffer_addr(next_wbuffer_addr),
        .alloc_wbuffer(alloc_wbuffer),
        // write request
        .wdata_in(wdata_in),
        .wr_en(wr_en),
        .wr_dram_addr(wr_dram_addr),
        .wr_wbuffer_addr(wr_wbuffer_addr),
        // read request
        .rd_en(rd_en),
        .rd_prefetch_addr(rd_prefetch_addr),
        .rd_dram_addr(rd_dram_addr),
        .rd_wbuffer_addr(rd_wbuffer_addr),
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
        .increase_wbuffer_credit(increase_wbuffer_credit),
        // start signal
        .running(running)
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

        #120
        fork
            // test request
            begin
                alloc_wbuffer = 1;
                #10;
                // one write
                wr_en = 1;
                write_cnt = 0;
                wr_dram_bucket = 10; // 10
                wdata_in = 0;
                wr_wbuffer_addr = 0; // 0

                alloc_wbuffer = 1;

                #10
                // wr_dram_bucket += 1; // 11
                wdata_in += 10; // 10
                write_cnt += 1;
                wr_wbuffer_addr += 1; // 1

                alloc_wbuffer = 1;

                #10
                // wr_dram_bucket += 1; // 12
                wdata_in += 10; // 20
                write_cnt += 1;

                wr_wbuffer_addr += 1; // 2

                alloc_wbuffer = 1;

                #10
                // wr_dram_bucket += 1; // 13
                wdata_in += 10; // 30
                write_cnt += 1;

                wr_wbuffer_addr += 1; // 3

                alloc_wbuffer = 0;

                #10
                wr_en = 0;

                #10
                // test one read
                rd_en = 1;
                rd_prefetch_addr = 0;
                read_cnt = 0;
                rd_dram_bucket = 10;
                rd_wbuffer_addr = 0;

                #10
                rd_prefetch_addr += 1; // 1
                // rd_dram_bucket += 1; // 11
                read_cnt += 1;
                rd_wbuffer_addr += 1; // 1

                #10
                rd_prefetch_addr += 1; // 2
                // rd_dram_bucket += 1; // 12
                read_cnt += 1;
                rd_wbuffer_addr += 1; // 2

                #10
                rd_prefetch_addr += 1; // 3
                // rd_dram_bucket += 1; // 13
                read_cnt += 1;
                rd_wbuffer_addr += 1; // 3

                #10
                rd_en = 0;
                alloc_wbuffer = 1;

                #10
                // both read and write to dram
                wr_en = 1;
                wr_dram_bucket = 40;
                wdata_in += 10; // 40
                write_cnt = 0;
                wr_wbuffer_addr += 1; // 4

                alloc_wbuffer = 1;

                rd_en = 1;
                rd_prefetch_addr += 1; // 4
                rd_dram_bucket = 80;
                read_cnt = 0;
                rd_wbuffer_addr += 1; // 4

                #10
                wdata_in += 10; // 50
                write_cnt += 1;
                wr_wbuffer_addr += 1; // 5

                alloc_wbuffer = 1;

                rd_prefetch_addr += 1; // 5
                read_cnt += 1;
                rd_wbuffer_addr += 1; // 5

                #10
                wdata_in += 10; // 60
                write_cnt += 1;
                wr_wbuffer_addr += 1; // 6

                alloc_wbuffer = 1;

                rd_prefetch_addr += 1; // 6
                read_cnt += 1;
                rd_wbuffer_addr += 1; // 6

                #10
                write_cnt += 1;
                wdata_in += 10; // 70
                wr_wbuffer_addr += 1; // 7

                rd_prefetch_addr += 1; // 7
                read_cnt += 1;
                rd_wbuffer_addr += 1; // 7

                alloc_wbuffer = 0;

                #10
                rd_en = 0;
                wr_en = 0;
                alloc_wbuffer = 1;

                #10
                // read buffer hit
                wr_en = 1;
                wr_dram_bucket = 100;
                wdata_in += 10; // 80
                write_cnt = 0;
                wr_wbuffer_addr += 1; // 0

                alloc_wbuffer = 1;

                rd_en = 1;
                rd_prefetch_addr += 1; // 8
                rd_dram_bucket = 100;
                read_cnt = 0;
                rd_wbuffer_addr += 1; // 0

                #10
                wdata_in += 10; // 90
                write_cnt += 1;
                wr_wbuffer_addr += 1; // 1

                alloc_wbuffer = 1;

                rd_prefetch_addr += 1; // 9
                read_cnt += 1;
                rd_wbuffer_addr += 1; // 1

                #10
                wdata_in += 10; // 100
                write_cnt += 1;
                wr_wbuffer_addr += 1; // 2

                alloc_wbuffer = 1;

                rd_prefetch_addr += 1; // 10
                read_cnt += 1;
                rd_wbuffer_addr += 1; // 2

                #10
                write_cnt += 1;
                wdata_in += 10; // 110
                wr_wbuffer_addr += 1; // 3

                rd_prefetch_addr += 1; // 11
                read_cnt += 1;
                rd_wbuffer_addr += 1; // 3

                alloc_wbuffer = 0;

                #10
                rd_en = 0;
                wr_en = 0;

                // test read and write hit wbuffer
                #100;
                alloc_wbuffer = 1;
                #10
                // both read and write to dram
                wr_en = 1;
                wr_dram_bucket = 120;
                wdata_in += 10; // 120
                write_cnt = 0;
                wr_wbuffer_addr += 1; // 4

                alloc_wbuffer = 1;

                rd_en = 1;
                rd_prefetch_addr += 1; // 12
                rd_dram_bucket = 120;
                read_cnt = 0;
                rd_wbuffer_addr += 1; // 4

                #10
                wdata_in += 10; // 130
                write_cnt += 1;
                wr_wbuffer_addr += 1; // 5

                alloc_wbuffer = 1;

                rd_prefetch_addr += 1; // 13
                read_cnt += 1;
                rd_wbuffer_addr += 1; // 5

                #10
                wdata_in += 10; // 140
                write_cnt += 1;
                wr_wbuffer_addr += 1; // 6

                alloc_wbuffer = 1;

                rd_prefetch_addr += 1; // 14
                read_cnt += 1;
                rd_wbuffer_addr += 1; // 6

                #10
                write_cnt += 1;
                wdata_in += 10; // 150
                wr_wbuffer_addr += 1; // 7

                rd_prefetch_addr += 1; // 15
                read_cnt += 1;
                rd_wbuffer_addr += 1; // 7

                alloc_wbuffer = 1;

                #10
                rd_en = 0;

                wr_en = 1;
                wr_dram_bucket = 160;
                wdata_in += 10; // 160
                write_cnt = 0;
                wr_wbuffer_addr += 1; // 0

                alloc_wbuffer = 1;

                #10
                wdata_in += 10; // 170
                write_cnt += 1;
                wr_wbuffer_addr += 1; // 1

                alloc_wbuffer = 1;

                #10
                wdata_in += 10; // 180
                write_cnt += 1;
                wr_wbuffer_addr += 1; // 2

                alloc_wbuffer = 1;

                #10
                write_cnt += 1;
                wdata_in += 10; // 190
                wr_wbuffer_addr += 1; // 3

                alloc_wbuffer = 0;

                #10
                wr_en = 0;

            end

            begin
                #240;
                req_rd = 0;
                #140;
                req_rd = 1;
                #70;
                req_rd = 0;
                #10;
                req_rd = 1;
                #10;
                req_rd = 0;
                #10;
                req_rd = 1;
            end

            // rdata from dram
            begin
                #400;
                rdata_in_valid = 1;
                rdata_in = 0;
                #10;
                rdata_in_valid = 1;
                rdata_in += 10;
                #10;
                rdata_in_valid = 1;
                rdata_in += 10;
                #10;
                rdata_in_valid = 1;
                rdata_in += 10;
                #10;
                rdata_in_valid = 0;
            end

            begin
                #430;
                repeat (8) begin
                    rdata_out_rd = 0;
                    #10;
                    rdata_out_rd = 1;
                    #10;
                end
            end

            begin
                #260;
                wdata_rd = 0;
                #20;
                wdata_rd = 1;
                #200;
                wdata_rd = 0;
                #10;
                wdata_rd = 1;
                #20;
                wdata_rd = 0;
                #10;
                wdata_rd = 1;
                #20;
                wdata_rd = 0;
                #10;
                wdata_rd = 1;
                #10;
                wdata_rd = 0;
                #10;
                wdata_rd = 1;
            end
        join

        #1000;
        $finish;
    end

endmodule
