`timescale 1ns / 1ps

module read_first_scheduler_tb(

    );

    parameter WBUFFER_ADDR_WIDTH = 6;
    parameter HBM_ADDR_WIDTH_PER_AXI_PORT = 23;
    parameter DRAM_BUCKET_ADDR_WIDTH = 4;
    parameter PREFETCH_ADDR_WIDTH = 8;
    parameter BATCH_SIZE = 4;
    parameter CELL_NUM_WIDTH = 5;

    localparam SRAM_READ_META_WIDTH = PREFETCH_ADDR_WIDTH;
    localparam DRAM_READ_META_WIDTH = SRAM_READ_META_WIDTH + DRAM_BUCKET_ADDR_WIDTH;
    localparam READ_REQ_WIDTH = SRAM_READ_META_WIDTH + HBM_ADDR_WIDTH_PER_AXI_PORT + WBUFFER_ADDR_WIDTH;
    localparam WRITE_REQ_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + WBUFFER_ADDR_WIDTH;
    localparam WBUFFER_SIZE = 1 << WBUFFER_ADDR_WIDTH;

    // clock and reset
    reg clk;
    reg rst_n;
    // read req
    wire [READ_REQ_WIDTH-1:0] read_req_in;
    reg read_req_valid;
    wire read_req_rd;
    // write req
    wire [WRITE_REQ_WIDTH-1:0] write_req_in;
    reg write_req_valid;
    wire write_req_rd;
    // req out
    wire [WBUFFER_ADDR_WIDTH-1:0] wbuffer_addr;
    wire [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] dram_addr;
    wire [DRAM_READ_META_WIDTH-1:0] read_meta_out;
    wire req_valid;
    wire req_type;
    reg req_out_rd;
    // start signal
    wire running;

    // read request
    wire [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] read_req_dram_addr;
    reg [PREFETCH_ADDR_WIDTH-1:0] read_req_prefetch_addr;
    reg [WBUFFER_ADDR_WIDTH-1:0] read_req_wbuffer_addr;
    wire [SRAM_READ_META_WIDTH-1:0] read_meta_in;

    reg [DRAM_BUCKET_ADDR_WIDTH-1:0] read_req_dram_bucket;
    reg [4:0] read_cnt;

    assign read_req_dram_addr = {read_req_dram_bucket, read_cnt, 1'b0};
    assign read_meta_in = {read_req_prefetch_addr};
    assign read_req_in = {read_meta_in, read_req_dram_addr, read_req_wbuffer_addr};

    // write request
    reg [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] write_req_dram_addr;
    reg [WBUFFER_ADDR_WIDTH-1:0] write_req_wbuffer_addr;

    reg [DRAM_BUCKET_ADDR_WIDTH-1:0] write_req_dram_bucket;
    reg [4:0] write_cnt;

    assign write_req_dram_addr = {write_req_dram_bucket, write_cnt, 1'b0};
    assign write_req_in = {write_req_dram_addr, write_req_wbuffer_addr};

    // dram read meta
    wire [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_bucket_out;
    wire [PREFETCH_ADDR_WIDTH-1:0] prefetch_addr_out;
    
    assign {dram_bucket_out, prefetch_addr_out} = read_meta_out;

    read_first_scheduler #(
        .WBUFFER_ADDR_WIDTH(WBUFFER_ADDR_WIDTH),
        .HBM_ADDR_WIDTH_PER_AXI_PORT(HBM_ADDR_WIDTH_PER_AXI_PORT),
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .BATCH_SIZE(BATCH_SIZE),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH)
    ) UUT (
        // clock and reset 
        .clk(clk),
        .rst_n(rst_n),
        // read req
        .read_req_in(read_req_in),
        .read_req_valid(read_req_valid),
        .read_req_rd(read_req_rd),
        // write req
        .write_req_in(write_req_in),
        .write_req_valid(write_req_valid),
        .write_req_rd(write_req_rd),
        // req out
        .wbuffer_addr(wbuffer_addr),
        .dram_addr(dram_addr),
        .read_meta_out(read_meta_out),
        .req_valid(req_valid),
        .req_type(req_type),
        .req_out_rd(req_out_rd),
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
        $dumpfile("read_first_scheduler_tb.vcd");
        $dumpvars(0, read_first_scheduler_tb);
    end

    initial begin
        rst_n = 0;
        read_req_valid = 0;
        write_req_valid = 0;
        req_out_rd = 0;

        read_req_dram_bucket = 0;
        write_req_dram_bucket = 0;
        read_cnt = 0;
        write_cnt = 0;

        read_req_prefetch_addr = 0;

        #11
        req_out_rd = 1;
        rst_n = 1;

        // test consecutive writes
        #10
        write_req_dram_bucket = 1;
        write_cnt = 0;
        write_req_wbuffer_addr = 0;
        write_req_valid = 1;

        #10
        write_cnt += 1; // 1
        write_req_wbuffer_addr += 1; // 1
        write_req_valid = 1;

        #10
        write_cnt += 1; // 2
        write_req_wbuffer_addr += 1; // 2
        write_req_valid = 1;

        #10
        write_cnt += 1; // 3
        write_req_wbuffer_addr += 1; // 3
        write_req_valid = 1;
        
        #10
        write_req_valid = 0;

        // test consecutive reads
        #10
        read_req_dram_bucket = 1;
        read_cnt = 0;
        read_req_valid = 1;
        read_req_wbuffer_addr = 0;

        #10
        read_cnt += 1; // 1
        read_req_prefetch_addr += 1; // 1
        read_req_wbuffer_addr += 1; // 1

        #10
        read_cnt += 1; // 2
        read_req_prefetch_addr += 1; // 2
        read_req_wbuffer_addr += 1; // 2

        #10
        read_cnt += 1; // 3
        read_req_prefetch_addr += 1; // 3
        read_req_wbuffer_addr += 1; // 3

        #10
        read_req_valid = 0;

        // test batch write and read
        #20
        // first write batch
        write_req_dram_bucket += 1; // 2
        write_cnt = 0;
        write_req_valid = 1;
        write_req_wbuffer_addr += 1; // 4

        #10
        write_cnt += 1; // 1
        write_req_valid = 1;
        write_req_wbuffer_addr += 1; // 5

        #10
        write_cnt += 1; // 2
        write_req_valid = 1;
        write_req_wbuffer_addr += 1; // 6

        // read batch
        read_cnt = 0;
        read_req_dram_bucket += 1; // 2
        read_req_valid = 1;
        read_req_prefetch_addr += 1; // 4
        read_req_wbuffer_addr += 1; // 4

        #10
        write_cnt += 1; // 3
        write_req_valid = 1;
        write_req_wbuffer_addr += 1; // 7

        read_cnt += 1; // 1
        read_req_valid = 1;
        read_req_prefetch_addr += 1; // 5
        read_req_wbuffer_addr += 1; // 5

        #10
        // next write batch
        write_req_dram_bucket += 1; // 3
        write_cnt = 0; // 3
        write_req_valid = 1;
        write_req_wbuffer_addr += 1; // 8

        #10
        write_cnt += 1; // 1
        write_req_valid = 1;
        write_req_wbuffer_addr += 1; // 9

        #10
        read_cnt += 1; // 2
        read_req_valid = 1;
        read_req_prefetch_addr += 1; // 6
        read_req_wbuffer_addr += 1; // 6

        #10
        read_cnt += 1; // 3
        read_req_valid = 1;
        read_req_prefetch_addr += 1; // 7
        read_req_wbuffer_addr += 1; // 7

        #10
        read_req_valid = 0;

        #20
        write_cnt += 1; // 2
        write_req_valid = 1;
        write_req_wbuffer_addr += 1; // 10

        #10
        write_cnt += 1; // 3
        write_req_valid = 1;
        write_req_wbuffer_addr += 1; // 11

        #10;
        write_req_valid = 0;

        // test write back pressure
        #10
        write_cnt = 0;
        write_req_dram_bucket += 1; // 4
        write_req_valid = 1;
        write_req_wbuffer_addr += 1; // 12
        
        #10
        write_cnt += 1; // 1
        write_req_valid = 1;
        write_req_wbuffer_addr += 1; // 13

        #10
        write_cnt += 1; // 2
        write_req_valid = 1;
        write_req_wbuffer_addr += 1; // 14
        req_out_rd = 0;

        #10;
        req_out_rd = 1;

        #10
        write_cnt += 1; // 3
        write_req_valid = 1;
        write_req_wbuffer_addr += 1; // 15

        #10
        req_out_rd = 0;
        write_req_valid = 0;

        #10
        req_out_rd = 1;

        // test priority
        #10;
        write_cnt = 0; // 0
        write_req_valid = 1;
        write_req_wbuffer_addr += 1; // 16

        read_cnt = 0; // 0
        read_req_valid = 1;
        read_req_prefetch_addr += 1; // 8
        read_req_wbuffer_addr += 1; // 8

        #10;
        write_cnt += 1; // 1
        write_req_valid = 1;
        write_req_wbuffer_addr += 1; // 17

        read_cnt += 1; // 1
        read_req_valid = 1;
        read_req_prefetch_addr += 1; // 9
        read_req_wbuffer_addr += 1; // 9

        #10;
        read_cnt += 1; // 2
        read_req_valid = 1;
        read_req_prefetch_addr += 1; // 10
        read_req_wbuffer_addr += 1; // 10

        #10;
        read_cnt += 1; // 3
        read_req_valid = 1;
        read_req_prefetch_addr += 1; // 11
        read_req_wbuffer_addr += 1; // 11

        #10;
        read_req_valid = 0;

        #20;
        write_cnt += 1; // 2
        write_req_valid = 1;
        write_req_wbuffer_addr += 1; // 18

        #10;
        write_cnt += 1; // 3
        write_req_valid = 1;
        write_req_wbuffer_addr += 1; // 19

        #10;
        write_req_valid = 0;

        #1000;
        $finish;
    end

endmodule
