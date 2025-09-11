`timescale 1ns / 1ps

module read_first_scheduler_tb(

    );

    parameter WBUFFER_ADDR_WIDTH = 8;
    parameter HBM_ADDR_WIDTH_PER_AXI_PORT = 23;
    parameter DRAM_BUCKET_ADDR_WIDTH = 16;
    parameter PREFETCH_ADDR_WIDTH = 8;
    parameter CELL_ID_WIDTH = 64;
    parameter BATCH_SIZE = 4;

    localparam SRAM_READ_META_WIDTH = PREFETCH_ADDR_WIDTH + CELL_ID_WIDTH;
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
    wire wbuffer_read;
    reg req_out_rd;
    reg wbuffer_read_rd;
    reg read_meta_wbuffer_rd;
    reg read_meta_dram_rd;
    // map
    reg  [WBUFFER_SIZE-1:0] wbuffer_valid_map;
    reg [DRAM_BUCKET_ADDR_WIDTH-1:0] wbuffer_id_map [0:WBUFFER_SIZE-1];
    // start signal
    wire running;

    wire [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] read_req_dram_addr;
    reg [WBUFFER_ADDR_WIDTH-1:0] read_req_wbuffer_addr;
    reg [PREFETCH_ADDR_WIDTH-1:0] read_req_prefetch_addr;
    reg [CELL_ID_WIDTH-1:0] read_req_cell_id;
    wire [SRAM_READ_META_WIDTH-1:0] read_meta_in;

    reg [DRAM_BUCKET_ADDR_WIDTH-1:0] read_req_dram_bucket;
    reg [4:0] read_cnt;
    assign read_req_dram_addr = {read_req_dram_bucket, read_cnt, 1'b0};

    assign read_meta_in = {read_req_prefetch_addr, read_req_cell_id};
    assign read_req_in = {read_meta_in, read_req_dram_addr, read_req_wbuffer_addr};

    reg [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] write_req_dram_addr;
    reg [WBUFFER_ADDR_WIDTH-1:0] write_req_wbuffer_addr;

    assign write_req_in = {write_req_dram_addr, write_req_wbuffer_addr};

    wire [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_bucket_out;
    wire [PREFETCH_ADDR_WIDTH-1:0] prefetch_addr_out;
    wire [CELL_ID_WIDTH-1:0] cell_id_out;

    reg [DRAM_BUCKET_ADDR_WIDTH-1:0] write_req_dram_bucket;
    reg [4:0] write_cnt;
    assign write_req_dram_addr = {write_req_dram_bucket, write_cnt, 1'b0};

    assign {dram_bucket_out, prefetch_addr_out, cell_id_out} = read_meta_out;

    read_first_scheduler #(
        .WBUFFER_ADDR_WIDTH(WBUFFER_ADDR_WIDTH),
        .HBM_ADDR_WIDTH_PER_AXI_PORT(HBM_ADDR_WIDTH_PER_AXI_PORT),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .CELL_ID_WIDTH(CELL_ID_WIDTH),
        .BATCH_SIZE(BATCH_SIZE)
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
        .wbuffer_read(wbuffer_read),
        .req_out_rd(req_out_rd),
        .wbuffer_read_rd(wbuffer_read_rd),
        .read_meta_wbuffer_rd(read_meta_wbuffer_rd),
        .read_meta_dram_rd(read_meta_dram_rd),
        // map
        .wbuffer_valid_map(wbuffer_valid_map),
        .wbuffer_id_map(wbuffer_id_map),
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

    integer i;
    initial begin
        rst_n = 0;
        read_req_valid = 0;
        write_req_valid = 0;
        req_out_rd = 0;
        wbuffer_read_rd = 0;
        read_meta_wbuffer_rd = 0;
        read_meta_dram_rd = 0;

        for (i = 0; i < WBUFFER_SIZE; i++) begin
            wbuffer_valid_map[i] = 0;
            wbuffer_id_map[i] = 0;
        end

        read_req_dram_bucket = 0;
        write_req_dram_bucket = 0;
        read_cnt = 0;
        write_cnt = 0;

        read_req_prefetch_addr = 0;
        read_req_cell_id = 0;

        #11
        req_out_rd = 1;
        wbuffer_read_rd = 1;
        read_meta_wbuffer_rd = 1;
        read_meta_dram_rd = 1;
        rst_n = 1;

        // test consecutive writes
        #10
        write_req_dram_bucket = 100;
        write_cnt = 0;
        wbuffer_valid_map[0] = 1;
        wbuffer_id_map[0] = write_req_dram_bucket; // 100

        write_req_wbuffer_addr = 0;
        write_req_valid = 1;

        #10
        write_cnt += 1; // 1
        wbuffer_valid_map[1] = 1;
        wbuffer_id_map[1] = write_req_dram_bucket; // 100

        write_req_wbuffer_addr += 1; // 1
        write_req_valid = 1;

        #10
        write_cnt += 1; // 2
        wbuffer_valid_map[0] = 0;
        wbuffer_valid_map[2] = 1;
        wbuffer_id_map[2] = write_req_dram_bucket; // 100
        
        write_req_wbuffer_addr += 1; // 2
        write_req_valid = 1;

        #10
        write_cnt += 1; // 3
        wbuffer_valid_map[1] = 0;
        wbuffer_valid_map[3] = 1;
        wbuffer_id_map[3] = write_req_dram_bucket; // 100

        write_req_wbuffer_addr += 1; // 3
        write_req_valid = 1;
        
        #10
        wbuffer_valid_map[2] = 0;
        write_req_valid = 0;

        // test consecutive reads
        #10
        read_req_dram_bucket = 100;
        read_cnt = 0;
        wbuffer_valid_map[3] = 0;
        read_req_valid = 1;
        read_req_wbuffer_addr = 0;

        #10
        read_cnt += 1; // 1
        read_req_wbuffer_addr += 1; // 1
        read_req_prefetch_addr += 1; // 1
        read_req_cell_id += 1; // 1

        #10
        read_cnt += 1; // 2
        read_req_wbuffer_addr += 1; // 2
        read_req_prefetch_addr += 1; // 2
        read_req_cell_id += 1; // 2

        #10
        read_cnt += 1; // 3
        read_req_wbuffer_addr += 1; // 3
        read_req_prefetch_addr += 1; // 3
        read_req_cell_id += 1; // 3

        #10
        read_req_valid = 0;

        // test batch write and read
        #20
        write_req_dram_bucket += 1; // 101
        write_cnt = 0;
        write_req_valid = 1;
        write_req_wbuffer_addr += 1; // 4
        wbuffer_valid_map[4] = 1;
        wbuffer_id_map[4] = write_req_dram_bucket; // 101

        #10
        write_cnt += 1; // 1
        write_req_valid = 1;
        write_req_wbuffer_addr += 1; // 5
        wbuffer_valid_map[5] = 1;
        wbuffer_id_map[5] = write_req_dram_bucket;

        #10
        write_cnt += 1; // 2
        wbuffer_valid_map[4] = 0;
        write_req_valid = 1;
        write_req_wbuffer_addr += 1; // 6
        wbuffer_valid_map[6] = 1;
        wbuffer_id_map[6] = write_req_dram_bucket;

        read_cnt = 0;
        read_req_dram_bucket += 1; // 101
        read_req_valid = 1;
        read_req_wbuffer_addr += 1; // 4
        read_req_prefetch_addr += 1; // 4
        read_req_cell_id += 1; // 4

        #10
        write_cnt += 1; // 3
        wbuffer_valid_map[5] = 0;
        write_req_valid = 1;
        write_req_wbuffer_addr += 1; // 7
        wbuffer_valid_map[7] = 1;
        wbuffer_id_map[7] = write_req_dram_bucket;

        read_cnt += 1; // 1
        read_req_valid = 1;
        read_req_wbuffer_addr += 1; // 5
        read_req_prefetch_addr += 1; // 5
        read_req_cell_id += 1; // 5

        #10
        write_req_valid = 0;
        wbuffer_valid_map[6] = 0;

        #20
        read_cnt += 1; // 2
        read_req_valid = 1;
        read_req_wbuffer_addr += 1; // 6
        read_req_prefetch_addr += 1; // 6
        read_req_cell_id += 1; // 6

        #10
        read_cnt += 1; // 3
        wbuffer_valid_map[7] = 0;
        read_req_valid = 1;
        read_req_wbuffer_addr += 1; // 7
        read_req_prefetch_addr += 1; // 7
        read_req_cell_id += 1; // 7

        #10
        read_req_valid = 0;

        // test read hit and write invalid
        #10
        write_cnt = 0;
        write_req_dram_bucket += 1; // 102
        write_req_valid = 1;
        write_req_wbuffer_addr += 1; // 8
        wbuffer_valid_map[8] = 1;
        wbuffer_id_map[8] = write_req_dram_bucket; // 102

        #10
        write_cnt += 1; // 1
        write_req_valid = 1;
        write_req_wbuffer_addr += 1; // 9
        wbuffer_valid_map[9] = 1;
        wbuffer_id_map[9] = write_req_dram_bucket; // 102

        #10
        write_cnt += 1; // 2
        wbuffer_valid_map[8] = 0;
        write_req_valid = 1;
        write_req_wbuffer_addr += 1; // 10
        wbuffer_valid_map[10] = 1;
        wbuffer_id_map[10] = write_req_dram_bucket; // 102

        #10
        write_cnt += 1; // 3
        wbuffer_valid_map[9] = 0;
        write_req_valid = 1;
        write_req_wbuffer_addr += 1; // 11
        wbuffer_valid_map[11] = 1;
        wbuffer_id_map[11] = write_req_dram_bucket; // 102

        #10
        write_cnt = 0;
        write_req_dram_bucket = 103;
        wbuffer_valid_map[10] = 0;
        write_req_valid = 1;
        write_req_wbuffer_addr += 1; // 12
        wbuffer_valid_map[12] = 1;
        wbuffer_id_map[12] = write_req_dram_bucket;

        read_cnt = 0;
        read_req_dram_bucket = 103;
        read_req_valid = 1;
        read_req_wbuffer_addr = 12;
        read_req_prefetch_addr += 1; // 8
        read_req_cell_id += 1; // 8

        #10
        write_cnt += 1; // 1
        wbuffer_valid_map[11] = 0;
        write_req_valid = 1;
        write_req_wbuffer_addr += 1; // 13
        wbuffer_valid_map[13] = 1;
        wbuffer_id_map[13] = write_req_dram_bucket; // 103

        read_cnt += 1; // 1
        read_req_valid = 1;
        read_req_wbuffer_addr += 1; // 13
        read_req_prefetch_addr += 1; // 9
        read_req_cell_id += 1; // 9

        #10
        wbuffer_valid_map[12] = 0;
        wbuffer_valid_map[14] = 1;
        wbuffer_id_map[14] = write_req_dram_bucket; // 103

        read_cnt += 1; // 2
        read_req_valid = 1;
        read_req_wbuffer_addr += 1; // 14
        read_req_prefetch_addr += 1; // 10
        read_req_cell_id += 1; // 10

        #10
        wbuffer_valid_map[13] = 0;
        
        read_cnt += 1; // 3
        read_req_valid = 1;
        read_req_wbuffer_addr += 1; // 15
        read_req_prefetch_addr += 1; // 11
        read_req_cell_id += 1; // 11

        write_cnt += 1; // 2
        write_req_valid = 1;
        write_req_wbuffer_addr += 1; // 14
        wbuffer_valid_map[15] = 1;
        wbuffer_id_map[15] = write_req_dram_bucket;

        #10
        write_cnt += 1; // 3
        wbuffer_valid_map[14] = 0;
        write_req_valid = 1;
        write_req_wbuffer_addr += 1; // 15

        read_req_valid = 0;

        #10
        wbuffer_valid_map[15] = 0;
        write_req_valid = 0;

        // test write back pressure
        #10
        write_cnt = 0;
        write_req_dram_bucket += 1; // 104
        write_req_valid = 1;
        write_req_wbuffer_addr += 1; // 16
        
        wbuffer_valid_map[16] = 1;
        wbuffer_id_map[16] = write_req_dram_bucket; // 104
        
        #10
        write_cnt += 1; // 1
        write_req_valid = 1;
        write_req_wbuffer_addr += 1; // 17


        #10
        write_cnt += 1; // 2
        wbuffer_valid_map[16] = 0;
        write_req_valid = 1;
        write_req_wbuffer_addr += 1; // 18
        req_out_rd = 0;
        wbuffer_valid_map[18] = 1;
        wbuffer_id_map[18] = write_req_dram_bucket; // 104

        #10
        write_cnt += 1; // 3
        write_req_valid = 1;
        write_req_wbuffer_addr += 1; // 19
        
        wbuffer_valid_map[19] = 1;
        wbuffer_id_map[19] = write_req_dram_bucket;
        req_out_rd = 1;

        #10
        req_out_rd = 0;
        write_req_valid = 0;
        wbuffer_read_rd = 0;

        #10
        req_out_rd = 1;

        #10
        wbuffer_read_rd = 1;

        // test read back pressure
        #10
        read_cnt = 0;
        read_req_dram_bucket += 1; // 104
        read_req_valid = 1;
        read_req_wbuffer_addr = 16;
        read_req_prefetch_addr += 1; // 12
        read_req_cell_id += 1; // 12

        #10
        read_cnt += 1; // 1
        req_out_rd = 0;
        read_req_valid = 1;
        read_req_wbuffer_addr = 17;
        read_meta_wbuffer_rd = 0;
        read_req_prefetch_addr += 1; // 13
        read_req_cell_id += 1; // 13

        #10
        req_out_rd = 1;
        read_meta_wbuffer_rd = 1;

        #10
        read_cnt += 1; // 2
        wbuffer_read_rd = 0;
        read_req_valid = 1;
        read_req_wbuffer_addr = 18;
        read_meta_dram_rd = 0;
        read_req_prefetch_addr += 1; // 14
        read_req_cell_id += 1; // 14

        #10
        read_meta_dram_rd = 1;

        #10
        read_cnt += 1;
        wbuffer_read_rd = 1;
        req_out_rd = 0;
        read_req_valid = 1;
        read_req_wbuffer_addr = 19;
        read_req_prefetch_addr += 1; // 15
        read_req_cell_id += 1; // 15

        #10
        req_out_rd = 1;
        read_meta_dram_rd = 0;

        #10
        read_req_valid = 0;
        wbuffer_valid_map[18] = 0;
        req_out_rd = 0;
        wbuffer_read_rd = 0;
        read_meta_wbuffer_rd = 0;

        #10
        req_out_rd = 1;

        #10
        wbuffer_read_rd = 1;

        #10
        read_meta_wbuffer_rd = 1;

        #10
        wbuffer_valid_map[19] = 0;
        read_meta_dram_rd = 1;

        #1000;
        $finish;
    end

endmodule
