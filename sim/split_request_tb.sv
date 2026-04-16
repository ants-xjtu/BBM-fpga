`timescale 1ns / 1ps

module split_request_tb (

    );

    parameter BATCH_SIZE = 16;
    parameter AXI_PORT_NUM = 8;
    parameter HBM_ADDR_WIDTH_PER_AXI_PORT = 23;
    parameter DRAM_BUCKET_ADDR_WIDTH = 14;
    parameter WBUFFER_ADDR_WIDTH = 8;
    parameter PREFETCH_ADDR_WIDTH = 9;
    parameter BATCH_PREFETCH_ADDR_WIDTH = PREFETCH_ADDR_WIDTH * BATCH_SIZE;

    localparam AXI_REQ_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + 1;
    localparam PRBS_WIDTH = 23;
    localparam TCQ = 1;
    localparam CLOCK_PERIOD = 10;
    localparam READ = 1'b0;
    localparam WRITE = 1'b1;

    // clock and reset
    reg clk;
    reg rst_n;

    // req in
    reg wbuffer_hit;
    reg req_valid_in;
    wire req_rd_in;
    reg [DRAM_BUCKET_ADDR_WIDTH-1:0] req_bucket_addr_in;
    reg [WBUFFER_ADDR_WIDTH-1:0] req_wbuffer_addr_in;
    reg req_type_in;
    reg [BATCH_PREFETCH_ADDR_WIDTH-1:0] req_batch_prefetch_addr;

    // req out
    wire req_valid_out;
    wire wbuffer_read_en;
    wire read_meta_dram_valid;
    wire read_meta_wbuffer_valid;
    wire req_type_out;
    reg req_rd_out;
    wire [WBUFFER_ADDR_WIDTH-1:0] req_wbuffer_addr_out;
    wire [DRAM_BUCKET_ADDR_WIDTH-1:0] req_bucket_addr_out;
    wire [$clog2(BATCH_SIZE)-1:0] cnt;
    wire [AXI_REQ_WIDTH-1:0] req_out;
    wire [PREFETCH_ADDR_WIDTH-1:0] req_prefetch_addr_out;

    wire running;

    // prbs for req out backpressure
    reg [PRBS_WIDTH-1:0] req_rd_prbs_seed;
    reg req_rd_prbs_load_seed;
    reg req_rd_prbs_en;
    wire [PRBS_WIDTH-1:0] req_rd_prbs_out;
    reg [1:0] req_rd_stall_cnt;
    wire [1:0] req_rd_stall_cycles;

    assign req_rd_stall_cycles = req_rd_prbs_out[1:0];

    split_request #(
        .BATCH_SIZE(BATCH_SIZE),
        .AXI_PORT_NUM(AXI_PORT_NUM),
        .HBM_ADDR_WIDTH_PER_AXI_PORT(HBM_ADDR_WIDTH_PER_AXI_PORT),
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .WBUFFER_ADDR_WIDTH(WBUFFER_ADDR_WIDTH),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .BATCH_PREFETCH_ADDR_WIDTH(BATCH_PREFETCH_ADDR_WIDTH),
        .TCQ(TCQ)
    ) UUT (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // req in
        .wbuffer_hit(wbuffer_hit),
        .req_valid_in(req_valid_in),
        .req_rd_in(req_rd_in),
        .req_bucket_addr_in(req_bucket_addr_in),
        .req_wbuffer_addr_in(req_wbuffer_addr_in),
        .req_type_in(req_type_in),
        .req_batch_prefetch_addr(req_batch_prefetch_addr),
        // req out
        .req_valid_out(req_valid_out),
        .wbuffer_read_en(wbuffer_read_en),
        .read_meta_dram_valid(read_meta_dram_valid),
        .read_meta_wbuffer_valid(read_meta_wbuffer_valid),
        .req_type_out(req_type_out),
        .req_rd_out(req_rd_out),
        .req_wbuffer_addr_out(req_wbuffer_addr_out),
        .req_bucket_addr_out(req_bucket_addr_out),
        .cnt(cnt),
        .req_out(req_out),
        .req_prefetch_addr_out(req_prefetch_addr_out),
        // start signal
        .running(running)
    );

    prbs #(
        .PRBS_WIDTH(PRBS_WIDTH),
        .SEED(23'h5a3c1e)
    ) req_rd_prbs_i (
        .clk(clk),
        .rst_n(rst_n),
        .prbs_seed(req_rd_prbs_seed),
        .prbs_load_seed(req_rd_prbs_load_seed),
        .prbs_en(req_rd_prbs_en),
        .prbs_out(req_rd_prbs_out)
    );

    always begin
        clk = 1'b1;
        #(CLOCK_PERIOD / 2);
        clk = 1'b0;
        #(CLOCK_PERIOD / 2);
    end

    initial begin
        $dumpfile("split_request_tb.vcd");
        $dumpvars(0, split_request_tb);
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            req_rd_out <= #TCQ 1'b0;
            req_rd_stall_cnt <= #TCQ 2'd0;
        end
        else if (~req_rd_out) begin
            if (req_rd_stall_cnt > 2'd1) begin
                req_rd_out <= #TCQ 1'b0;
                req_rd_stall_cnt <= #TCQ req_rd_stall_cnt - 1'b1;
            end
            else begin
                req_rd_out <= #TCQ 1'b1;
                req_rd_stall_cnt <= #TCQ 2'd0;
            end
        end
        else if (req_valid_out && req_rd_out) begin
            if (req_rd_stall_cycles != 2'd0) begin
                req_rd_out <= #TCQ 1'b0;
                req_rd_stall_cnt <= #TCQ req_rd_stall_cycles;
            end
        end
    end

    initial begin
        rst_n = 1'b0;
        wbuffer_hit = 1'b0;
        req_valid_in = 1'b0;
        req_bucket_addr_in = {DRAM_BUCKET_ADDR_WIDTH{1'b0}};
        req_wbuffer_addr_in = {WBUFFER_ADDR_WIDTH{1'b0}};
        req_type_in = READ;
        req_batch_prefetch_addr = {BATCH_PREFETCH_ADDR_WIDTH{1'b0}};
        req_rd_out = 1'b0;

        req_rd_prbs_seed = 23'h13579b;
        req_rd_prbs_load_seed = 1'b0;
        req_rd_prbs_en = 1'b0;
        req_rd_stall_cnt = 2'd0;

        #11;
        rst_n = 1'b1;
        req_rd_prbs_load_seed = 1'b1;

        #(CLOCK_PERIOD);
        req_rd_prbs_load_seed = 1'b0;
        req_rd_prbs_en = 1'b1;

        #(CLOCK_PERIOD * 2);

        // write hit
        wbuffer_hit = 1'b1;
        req_valid_in = 1'b1;
        req_bucket_addr_in = 4'ha;
        req_wbuffer_addr_in = 4'h3;
        req_type_in = WRITE;
        #(CLOCK_PERIOD);
        req_valid_in = 1'b0;

        #(CLOCK_PERIOD * 20);

        // write miss
        wbuffer_hit = 1'b0;
        req_valid_in = 1'b1;
        req_bucket_addr_in = 4'h5;
        req_wbuffer_addr_in = 4'h9;
        req_type_in = WRITE;
        #(CLOCK_PERIOD);

        // read hit
        wbuffer_hit = 1'b1;
        req_valid_in = 1'b1;
        req_bucket_addr_in = 4'hc;
        req_wbuffer_addr_in = 4'h6;
        req_type_in = READ;
        #(CLOCK_PERIOD);
        req_valid_in = 1'b0;

        #(CLOCK_PERIOD * 8);

        // read miss
        wbuffer_hit = 1'b0;
        req_valid_in = 1'b1;
        req_bucket_addr_in = 4'h2;
        req_wbuffer_addr_in = 4'he;
        req_type_in = READ;
        #(CLOCK_PERIOD);
        req_valid_in = 1'b0;

        #1000;
        $finish;
    end

endmodule
