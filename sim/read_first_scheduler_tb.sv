`timescale 1ns / 1ps

module read_first_scheduler_tb(

    );

    parameter CELL_HBM_ADDR_WIDTH = 23;
    parameter CELL_WBUFFER_ADDR_WIDTH = 6;
    parameter PD_ID_WIDTH = 20;
    parameter CELL_PREFETCH_ADDR_WIDTH = 8;
    parameter CELL_ID_WIDTH = 64;
    parameter BATCH_SIZE = 4;

    localparam READ_REQ_WIDTH = CELL_HBM_ADDR_WIDTH + CELL_WBUFFER_ADDR_WIDTH + PD_ID_WIDTH;
    localparam WRITE_REQ_WIDTH = CELL_HBM_ADDR_WIDTH + CELL_WBUFFER_ADDR_WIDTH + PD_ID_WIDTH;
    localparam WBUFFER_SIZE = 1 << CELL_WBUFFER_ADDR_WIDTH;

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
    wire [CELL_WBUFFER_ADDR_WIDTH-1:0] wbuffer_addr;
    wire [CELL_HBM_ADDR_WIDTH-1:0] hbm_addr; 
    wire wbuffer_read;
    wire req_type;
    wire req_valid;
    reg req_out_rd;
    reg wbuffer_read_rd;
    reg read_meta_wbuffer_rd;
    reg read_meta_dram_rd;
    // map
    reg wbuffer_valid_map [0:WBUFFER_SIZE-1];
    reg [PD_ID_WIDTH-1:0] wbuffer_pd_id_map [0:WBUFFER_SIZE-1];

    reg [CELL_HBM_ADDR_WIDTH-1:0] read_req_hbm_addr;
    reg [CELL_WBUFFER_ADDR_WIDTH-1:0] read_req_wbuffer_addr;
    reg [PD_ID_WIDTH-1:0] read_req_pd_id;

    assign read_req_in = {read_req_hbm_addr, read_req_wbuffer_addr, read_req_pd_id};

    reg [CELL_HBM_ADDR_WIDTH-1:0] write_req_hbm_addr;
    reg [CELL_WBUFFER_ADDR_WIDTH-1:0] write_req_wbuffer_addr;
    reg [PD_ID_WIDTH-1:0] write_req_pd_id;

    assign write_req_in = {write_req_hbm_addr, write_req_wbuffer_addr, write_req_pd_id};

    read_first_scheduler #(
        .CELL_HBM_ADDR_WIDTH(CELL_HBM_ADDR_WIDTH),
        .CELL_WBUFFER_ADDR_WIDTH(CELL_WBUFFER_ADDR_WIDTH),
        .PD_ID_WIDTH(PD_ID_WIDTH),
        .CELL_PREFETCH_ADDR_WIDTH(CELL_PREFETCH_ADDR_WIDTH),
        .CELL_ID_WIDTH(CELL_ID_WIDTH),
        .BATCH_SIZE(BATCH_SIZE)
    ) UUT (
        .clk(clk),
        .rst_n(rst_n),
        .read_req_in(read_req_in),
        .read_req_valid(read_req_valid),
        .read_req_rd(read_req_rd),
        .write_req_in(write_req_in),
        .write_req_valid(write_req_valid),
        .write_req_rd(write_req_rd),
        .wbuffer_addr(wbuffer_addr),
        .hbm_addr(hbm_addr),
        .wbuffer_read(wbuffer_read),
        .wbuffer_read_rd(wbuffer_read_rd),
        .req_type(req_type),
        .req_valid(req_valid),
        .req_out_rd(req_out_rd),
        .read_meta_wbuffer_rd(read_meta_wbuffer_rd),
        .read_meta_dram_rd(read_meta_dram_rd),
        .wbuffer_valid_map(wbuffer_valid_map),
        .wbuffer_pd_id_map(wbuffer_pd_id_map)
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
            wbuffer_pd_id_map[i] = 0;
        end

        #11
        req_out_rd = 1;
        wbuffer_read_rd = 1;
        read_meta_wbuffer_rd = 1;
        read_meta_dram_rd = 1;
        rst_n = 1;

        // test consecutive writes
        #10
        wbuffer_valid_map[0] = 1;
        wbuffer_pd_id_map[0] = 100;

        write_req_hbm_addr = 1024;
        write_req_wbuffer_addr = 0;
        write_req_pd_id = 100;
        write_req_valid = 1;

        #10
        wbuffer_valid_map[1] = 1;
        wbuffer_pd_id_map[1] = 100;

        write_req_hbm_addr += 256;
        write_req_wbuffer_addr += 1; // 1
        write_req_pd_id = 100;
        write_req_valid = 1;

        #10
        wbuffer_valid_map[0] = 0;
        wbuffer_valid_map[2] = 1;
        wbuffer_pd_id_map[2] = 100;
        
        write_req_hbm_addr += 256;
        write_req_wbuffer_addr += 1; // 2
        write_req_pd_id = 100;
        write_req_valid = 1;

        #10
        wbuffer_valid_map[1] = 0;
        wbuffer_valid_map[3] = 1;
        wbuffer_pd_id_map[3] = 100;

        write_req_hbm_addr += 256;
        write_req_wbuffer_addr += 1; // 3
        write_req_pd_id = 100;
        write_req_valid = 1;
        
        #10
        wbuffer_valid_map[2] = 0;
        write_req_valid = 0;

        // test consecutive reads
        #10
        wbuffer_valid_map[3] = 0;
        read_req_valid = 1;
        read_req_hbm_addr = 1024;
        read_req_wbuffer_addr = 0;
        read_req_pd_id = 100;

        #10
        read_req_hbm_addr += 256;
        read_req_wbuffer_addr += 1; // 1
        read_req_pd_id = 100;

        #10
        read_req_hbm_addr += 256;
        read_req_wbuffer_addr += 1; // 2
        read_req_pd_id = 100;

        #10
        read_req_hbm_addr += 256;
        read_req_wbuffer_addr += 1; // 3
        read_req_pd_id = 100;

        #10
        read_req_valid = 0;

        // test batch write and read
        #20
        write_req_valid = 1;
        write_req_hbm_addr = 2048;
        write_req_wbuffer_addr += 1; // 4
        write_req_pd_id = 101;
        wbuffer_valid_map[4] = 1;
        wbuffer_pd_id_map[4] = 101;

        #10
        write_req_valid = 1;
        write_req_hbm_addr += 256;
        write_req_wbuffer_addr += 1; // 5
        write_req_pd_id = 101;
        wbuffer_valid_map[5] = 1;
        wbuffer_pd_id_map[5] = 101;

        #10
        wbuffer_valid_map[4] = 0;
        write_req_valid = 1;
        write_req_hbm_addr += 256;
        write_req_wbuffer_addr += 1; // 6
        write_req_pd_id = 101;
        wbuffer_valid_map[6] = 1;
        wbuffer_pd_id_map[6] = 101;

        read_req_valid = 1;
        read_req_hbm_addr += 256;
        read_req_wbuffer_addr += 1; // 4
        read_req_pd_id = 101;

        #10
        wbuffer_valid_map[5] = 0;
        write_req_valid = 1;
        write_req_hbm_addr += 256;
        write_req_wbuffer_addr += 1; // 7
        write_req_pd_id = 101;
        wbuffer_valid_map[7] = 1;
        wbuffer_pd_id_map[7] = 101;

        read_req_valid = 1;
        read_req_hbm_addr += 256;
        read_req_wbuffer_addr += 1; // 5
        read_req_pd_id = 101;

        #10
        write_req_valid = 0;
        wbuffer_valid_map[6] = 0;

        #20
        read_req_valid = 1;
        read_req_hbm_addr += 256;
        read_req_wbuffer_addr += 1; // 6
        read_req_pd_id = 101;

        #10
        wbuffer_valid_map[7] = 0;
        read_req_valid = 1;
        read_req_hbm_addr += 256;
        read_req_wbuffer_addr += 1; // 7
        read_req_pd_id = 101;

        #10
        read_req_valid = 0;

        // test read hit and write invalid
        #10
        write_req_valid = 1;
        write_req_hbm_addr = 3072;
        write_req_wbuffer_addr += 1; // 8
        write_req_pd_id = 102;
        wbuffer_valid_map[8] = 1;
        wbuffer_pd_id_map[8] = 102;

        #10
        write_req_valid = 1;
        write_req_hbm_addr += 256;
        write_req_wbuffer_addr += 1; // 9
        write_req_pd_id = 102;
        wbuffer_valid_map[9] = 1;
        wbuffer_pd_id_map[9] = 102;

        #10
        wbuffer_valid_map[8] = 0;
        write_req_valid = 1;
        write_req_hbm_addr += 256;
        write_req_wbuffer_addr += 1; // 10
        write_req_pd_id = 102;
        wbuffer_valid_map[10] = 1;
        wbuffer_pd_id_map[10] = 102;

        #10
        wbuffer_valid_map[9] = 0;
        write_req_valid = 1;
        write_req_hbm_addr += 256;
        write_req_wbuffer_addr += 1; // 11
        write_req_pd_id = 102;
        wbuffer_valid_map[11] = 1;
        wbuffer_pd_id_map[11] = 102;

        #10
        wbuffer_valid_map[10] = 0;
        write_req_valid = 1;
        write_req_hbm_addr = 4096;
        write_req_wbuffer_addr += 1; // 12
        write_req_pd_id = 103;
        wbuffer_valid_map[12] = 1;
        wbuffer_pd_id_map[12] = 103;

        read_req_valid = 1;
        read_req_hbm_addr = 4096;
        read_req_wbuffer_addr = 12;
        read_req_pd_id = 103;

        #10
        wbuffer_valid_map[11] = 0;
        write_req_valid = 1;
        write_req_hbm_addr += 256;
        write_req_wbuffer_addr += 1; // 13
        write_req_pd_id = 103;
        wbuffer_valid_map[13] = 1;
        wbuffer_pd_id_map[13] = 103;

        read_req_valid = 1;
        read_req_hbm_addr += 256;
        read_req_wbuffer_addr += 1; // 13
        read_req_pd_id = 103;

        #10
        wbuffer_valid_map[12] = 0;
        
        read_req_valid = 1;
        read_req_hbm_addr += 256;
        read_req_wbuffer_addr += 1; // 14
        read_req_pd_id = 103;

        wbuffer_valid_map[14] = 1;
        wbuffer_pd_id_map[14] = 103;

        #10
        wbuffer_valid_map[13] = 0;
        
        read_req_valid = 1;
        read_req_hbm_addr += 256;
        read_req_wbuffer_addr += 1; // 15
        read_req_pd_id = 103;

        write_req_valid = 1;
        write_req_hbm_addr += 256;
        write_req_wbuffer_addr += 1; // 14
        write_req_pd_id = 103;
        wbuffer_valid_map[15] = 1;
        wbuffer_pd_id_map[15] = 103;

        #10
        wbuffer_valid_map[14] = 0;
        write_req_valid = 1;
        write_req_hbm_addr += 256;
        write_req_wbuffer_addr += 1; // 15
        write_req_pd_id = 103;

        read_req_valid = 0;

        #10
        wbuffer_valid_map[15] = 0;
        write_req_valid = 0;

        // test write back pressure
        #10
        write_req_valid = 1;
        write_req_hbm_addr = 8192;
        write_req_wbuffer_addr += 1; // 16
        write_req_pd_id = 104;
        
        wbuffer_valid_map[16] = 1;
        wbuffer_pd_id_map[16] = 104;
        
        #10
        write_req_valid = 1;
        write_req_hbm_addr += 256;
        write_req_wbuffer_addr += 1; // 17
        write_req_pd_id = 104;

        #10
        wbuffer_valid_map[16] = 0;
        write_req_valid = 1;
        write_req_hbm_addr += 256;
        write_req_wbuffer_addr += 1; // 18
        write_req_pd_id = 104;
        req_out_rd = 0;
        wbuffer_valid_map[18] = 1;
        wbuffer_pd_id_map[18] = 104;

        #10
        write_req_valid = 1;
        write_req_hbm_addr += 256;
        write_req_wbuffer_addr += 1; // 19
        write_req_pd_id = 104;
        
        wbuffer_valid_map[19] = 1;
        wbuffer_pd_id_map[19] = 104;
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
        read_req_valid = 1;
        read_req_hbm_addr = 8192;
        read_req_wbuffer_addr = 16;
        read_req_pd_id = 104;

        #10
        req_out_rd = 0;
        read_req_valid = 1;
        read_req_hbm_addr += 256;
        read_req_wbuffer_addr = 17;
        read_req_pd_id = 104;
        read_meta_wbuffer_rd = 0;

        #10
        req_out_rd = 1;
        read_meta_wbuffer_rd = 1;

        #10
        wbuffer_read_rd = 0;
        read_req_valid = 1;
        read_req_hbm_addr += 256;
        read_req_wbuffer_addr = 18;
        read_req_pd_id = 104;
        read_meta_dram_rd = 0;

        #10
        read_meta_dram_rd = 1;

        #10
        wbuffer_read_rd = 1;
        req_out_rd = 0;
        read_req_valid = 1;
        read_req_hbm_addr += 256;
        read_req_wbuffer_addr = 19;
        read_req_pd_id = 104;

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
