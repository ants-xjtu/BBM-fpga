`timescale 1ns / 1ps

module split_request_tb;

    localparam BATCH_SIZE = 16;
    localparam AXI_PORT_NUM = 8;
    localparam AXI_PORT_SEL_WIDTH = $clog2(AXI_PORT_NUM);
    localparam HBM_ADDR_WIDTH_PER_AXI_PORT = 23;
    localparam DRAM_BUCKET_ADDR_WIDTH = 14;
    localparam WBUFFER_ADDR_WIDTH = 8;
    localparam PREFETCH_ADDR_WIDTH = 9;
    localparam BATCH_PREFETCH_ADDR_WIDTH = PREFETCH_ADDR_WIDTH * BATCH_SIZE;
    localparam AXI_REQ_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + 1;
    localparam SLOT_IDX_NUM = BATCH_SIZE / AXI_PORT_NUM;
    localparam SLOT_IDX_WIDTH = (SLOT_IDX_NUM <= 1) ? 1 : $clog2(SLOT_IDX_NUM);
    localparam ADDR_ALIGN_WIDTH = 4;
    localparam ADDR_PREFIX_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT - AXI_PORT_SEL_WIDTH
        - DRAM_BUCKET_ADDR_WIDTH - SLOT_IDX_WIDTH - ADDR_ALIGN_WIDTH;
    localparam READ = 1'b0;
    localparam WRITE = 1'b1;

    reg clk;
    reg rst_n;

    reg wbuffer_hit;
    reg req_valid_in;
    wire req_rd_in;
    reg [DRAM_BUCKET_ADDR_WIDTH-1:0] req_bucket_addr_in;
    reg [WBUFFER_ADDR_WIDTH-1:0] req_wbuffer_addr_in;
    reg req_type_in;
    reg [BATCH_PREFETCH_ADDR_WIDTH-1:0] req_batch_prefetch_addr;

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

    integer i;

    function automatic [AXI_REQ_WIDTH-1:0] make_req;
        input [DRAM_BUCKET_ADDR_WIDTH-1:0] bucket;
        input [SLOT_IDX_WIDTH-1:0] slot_idx;
        input [AXI_PORT_SEL_WIDTH-1:0] port_sel;
        input req_type;
        begin
            make_req = {
                port_sel,
                {ADDR_PREFIX_WIDTH{1'b0}},
                bucket,
                slot_idx,
                {ADDR_ALIGN_WIDTH{1'b0}},
                req_type
            };
        end
    endfunction

    task automatic reset_dut;
        begin
            wbuffer_hit = 1'b0;
            req_valid_in = 1'b0;
            req_bucket_addr_in = {DRAM_BUCKET_ADDR_WIDTH{1'b0}};
            req_wbuffer_addr_in = {WBUFFER_ADDR_WIDTH{1'b0}};
            req_type_in = READ;
            req_batch_prefetch_addr = {BATCH_PREFETCH_ADDR_WIDTH{1'b0}};
            req_rd_out = 1'b0;

            rst_n = 1'b0;
            repeat (3) @(posedge clk);
            rst_n = 1'b1;
            req_rd_out = 1'b1;
            repeat (2) @(posedge clk);
        end
    endtask

    task automatic send_req;
        input hit;
        input [DRAM_BUCKET_ADDR_WIDTH-1:0] bucket;
        input [WBUFFER_ADDR_WIDTH-1:0] wbuffer_addr;
        input req_type;
        begin : send_req_blk
            @(negedge clk);
            wbuffer_hit = hit;
            req_bucket_addr_in = bucket;
            req_wbuffer_addr_in = wbuffer_addr;
            req_type_in = req_type;
            req_valid_in = 1'b1;
            forever begin
                @(posedge clk);
                if (req_rd_in) begin
                    @(negedge clk);
                    req_valid_in = 1'b0;
                    disable send_req_blk;
                end
            end
        end
    endtask

    split_request #(
        .BATCH_SIZE(BATCH_SIZE),
        .AXI_PORT_NUM(AXI_PORT_NUM),
        .HBM_ADDR_WIDTH_PER_AXI_PORT(HBM_ADDR_WIDTH_PER_AXI_PORT),
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .WBUFFER_ADDR_WIDTH(WBUFFER_ADDR_WIDTH),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .BATCH_PREFETCH_ADDR_WIDTH(BATCH_PREFETCH_ADDR_WIDTH)
    ) UUT (
        .clk(clk),
        .rst_n(rst_n),
        .wbuffer_hit(wbuffer_hit),
        .req_valid_in(req_valid_in),
        .req_rd_in(req_rd_in),
        .req_bucket_addr_in(req_bucket_addr_in),
        .req_wbuffer_addr_in(req_wbuffer_addr_in),
        .req_type_in(req_type_in),
        .req_batch_prefetch_addr(req_batch_prefetch_addr),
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
        .running(running)
    );

    always begin
        clk = 1'b1;
        #5;
        clk = 1'b0;
        #5;
    end

    initial begin
        $dumpfile("split_request_tb.vcd");
        $dumpvars(0, split_request_tb);
    end

    initial begin
        reset_dut();

        send_req(1'b0, 14'h0123, 8'h55, READ);

        for (i = 0; i < BATCH_SIZE; i = i + 1) begin
            @(posedge clk);
            if (!req_valid_out) $fatal(1, "expected req_valid_out high at cnt=%0d", i);
            if (!read_meta_dram_valid) $fatal(1, "expected dram read meta valid at cnt=%0d", i);
            if (read_meta_wbuffer_valid) $fatal(1, "unexpected wbuffer meta valid at cnt=%0d", i);
            if (req_out !== make_req(14'h0123, i / AXI_PORT_NUM, i % AXI_PORT_NUM, READ)) begin
                $fatal(1, "unexpected req_out at cnt=%0d", i);
            end
        end

        @(posedge clk);
        if (req_valid_out) $fatal(1, "request stream should finish after one batch");

        #20;
        $finish;
    end

endmodule
