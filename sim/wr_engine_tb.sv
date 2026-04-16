`timescale 1ns / 1ps

module wr_engine_tb;

    localparam N = 2;
    localparam HBM_ADDR_WIDTH_PER_AXI_PORT = 23;
    localparam HBM_DATA_WIDTH = 8;
    localparam CHUNK_DATA_WIDTH = 16;
    localparam TXN_DATA_WIDTH = 64;
    localparam BURST_LENGTH = 4;
    localparam BURST_SIZE = 5;
    localparam STACK_WIDTH = 1;
    localparam STACK_ID = 0;
    localparam AXI_PORT_WIDTH = 4;
    localparam ENGINE_ID = 0;
    localparam AXI_ADDR_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + AXI_PORT_WIDTH + STACK_WIDTH + BURST_SIZE;
    localparam AXI_REQ_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + BURST_LENGTH + 1;
    localparam CHUNKS_PER_TXN = TXN_DATA_WIDTH / CHUNK_DATA_WIDTH;
    localparam READ = 1'b0;
    localparam WRITE = 1'b1;

    reg clk;
    reg rst_n;

    wire [AXI_REQ_WIDTH-1:0] req;
    reg [BURST_LENGTH-1:0] burst_len;
    reg req_valid;
    wire req_rdy;
    reg [CHUNK_DATA_WIDTH-1:0] wdata;
    reg wdata_last;
    reg wdata_valid;
    wire wdata_rdy;
    wire [CHUNK_DATA_WIDTH-1:0] rdata;
    wire rdata_last;
    wire rdata_valid;
    reg rdata_rdy;
    wire wresp_valid;
    wire [5:0] wresp_id;

    wire [AXI_ADDR_WIDTH-1:0] axi_awaddr;
    wire axi_awvalid;
    wire [5:0] axi_awid;
    reg axi_awready;
    wire [1:0] axi_awburst;
    wire [2:0] axi_awsize;
    wire [BURST_LENGTH-1:0] axi_awlen;
    wire [HBM_DATA_WIDTH-1:0] axi_wdata;
    wire [HBM_DATA_WIDTH/8-1:0] axi_wstrb;
    wire axi_wlast;
    wire axi_wvalid;
    reg axi_wready;
    wire axi_bready;
    reg [5:0] axi_bid;
    reg [1:0] axi_bresp;
    reg axi_bvalid;
    wire [AXI_ADDR_WIDTH-1:0] axi_araddr;
    wire axi_arvalid;
    wire [5:0] axi_arid;
    reg axi_arready;
    wire [1:0] axi_arburst;
    wire [2:0] axi_arsize;
    wire [BURST_LENGTH-1:0] axi_arlen;
    wire axi_rready;
    reg [5:0] axi_rid;
    reg [HBM_DATA_WIDTH-1:0] axi_rdata;
    reg [1:0] axi_rresp;
    reg axi_rlast;
    reg axi_rvalid;
    wire running;

    reg [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] req_addr;
    reg req_type;
    integer beat_idx;

    assign req = {req_addr, burst_len, req_type};

    task automatic send_write_chunk;
        input [CHUNK_DATA_WIDTH-1:0] data_value;
        input last_value;
        begin : send_write_chunk_blk
            @(negedge clk);
            wdata = data_value;
            wdata_last = last_value;
            wdata_valid = 1'b1;
            forever begin
                @(posedge clk);
                if (wdata_rdy) begin
                    @(negedge clk);
                    wdata_valid = 1'b0;
                    wdata_last = 1'b0;
                    wdata = {CHUNK_DATA_WIDTH{1'b0}};
                    disable send_write_chunk_blk;
                end
            end
        end
    endtask

    task automatic push_read_beat;
        input [HBM_DATA_WIDTH-1:0] data_value;
        input last_value;
        begin : push_read_beat_blk
            @(negedge clk);
            axi_rdata = data_value;
            axi_rlast = last_value;
            axi_rvalid = 1'b1;
            forever begin
                @(posedge clk);
                if (axi_rready) begin
                    @(negedge clk);
                    axi_rvalid = 1'b0;
                    axi_rlast = 1'b0;
                    axi_rdata = {HBM_DATA_WIDTH{1'b0}};
                    disable push_read_beat_blk;
                end
            end
        end
    endtask

    wr_engine #(
        .N(N),
        .HBM_ADDR_WIDTH_PER_AXI_PORT(HBM_ADDR_WIDTH_PER_AXI_PORT),
        .HBM_DATA_WIDTH(HBM_DATA_WIDTH),
        .CHUNK_DATA_WIDTH(CHUNK_DATA_WIDTH),
        .TXN_DATA_WIDTH(TXN_DATA_WIDTH),
        .BURST_LENGTH(BURST_LENGTH),
        .BURST_SIZE(BURST_SIZE),
        .STACK_WIDTH(STACK_WIDTH),
        .AXI_PORT_WIDTH(AXI_PORT_WIDTH),
        .STACK_ID(STACK_ID),
        .ENGINE_ID(ENGINE_ID)
    ) UUT (
        .clk(clk),
        .rst_n(rst_n),
        .req(req),
        .req_valid(req_valid),
        .req_rdy(req_rdy),
        .wdata(wdata),
        .wdata_last(wdata_last),
        .wdata_valid(wdata_valid),
        .wdata_rdy(wdata_rdy),
        .rdata(rdata),
        .rdata_last(rdata_last),
        .rdata_valid(rdata_valid),
        .rdata_rdy(rdata_rdy),
        .wresp_valid(wresp_valid),
        .wresp_id(wresp_id),
        .axi_awaddr(axi_awaddr),
        .axi_awvalid(axi_awvalid),
        .axi_awready(axi_awready),
        .axi_awid(axi_awid),
        .axi_awburst(axi_awburst),
        .axi_awsize(axi_awsize),
        .axi_awlen(axi_awlen),
        .axi_araddr(axi_araddr),
        .axi_arvalid(axi_arvalid),
        .axi_arready(axi_arready),
        .axi_arid(axi_arid),
        .axi_arburst(axi_arburst),
        .axi_arsize(axi_arsize),
        .axi_arlen(axi_arlen),
        .axi_wdata(axi_wdata),
        .axi_wstrb(axi_wstrb),
        .axi_wlast(axi_wlast),
        .axi_wvalid(axi_wvalid),
        .axi_wready(axi_wready),
        .axi_bready(axi_bready),
        .axi_bid(axi_bid),
        .axi_bresp(axi_bresp),
        .axi_bvalid(axi_bvalid),
        .axi_rready(axi_rready),
        .axi_rid(axi_rid),
        .axi_rdata(axi_rdata),
        .axi_rresp(axi_rresp),
        .axi_rlast(axi_rlast),
        .axi_rvalid(axi_rvalid),
        .running(running)
    );

    always begin
        clk = 1'b1;
        #5;
        clk = 1'b0;
        #5;
    end

    initial begin
        $dumpfile("wr_engine_tb.vcd");
        $dumpvars(0, wr_engine_tb);
    end

    initial begin
        rst_n = 1'b0;
        req_valid = 1'b0;
        burst_len = (TXN_DATA_WIDTH / HBM_DATA_WIDTH) - 1;
        req_addr = {HBM_ADDR_WIDTH_PER_AXI_PORT{1'b0}};
        req_type = READ;
        wdata = {CHUNK_DATA_WIDTH{1'b0}};
        wdata_last = 1'b0;
        wdata_valid = 1'b0;
        rdata_rdy = 1'b0;
        axi_awready = 1'b0;
        axi_arready = 1'b0;
        axi_wready = 1'b0;
        axi_bid = 6'd0;
        axi_bresp = 2'd0;
        axi_bvalid = 1'b0;
        axi_rid = 6'd0;
        axi_rdata = {HBM_DATA_WIDTH{1'b0}};
        axi_rresp = 2'd0;
        axi_rlast = 1'b0;
        axi_rvalid = 1'b0;

        #11;
        rst_n = 1'b1;
        axi_awready = 1'b1;
        axi_arready = 1'b1;
        axi_wready = 1'b1;
        rdata_rdy = 1'b1;

        @(negedge clk);
        req_addr = 23'h123456;
        req_type = WRITE;
        req_valid = 1'b1;
        @(posedge clk);
        @(negedge clk);
        req_valid = 1'b0;

        if (!axi_awvalid) $fatal(1, "expected write address valid");
        if (axi_awlen !== burst_len) $fatal(1, "unexpected awlen");

        send_write_chunk(16'h1122, 1'b0);
        @(posedge clk);
        if (!(axi_wvalid && (axi_wdata == 8'h22) && !axi_wlast)) begin
            $fatal(1, "unexpected first write beat");
        end
        @(posedge clk);
        if (!(axi_wvalid && (axi_wdata == 8'h11) && !axi_wlast)) begin
            $fatal(1, "unexpected second write beat");
        end

        for (beat_idx = 1; beat_idx < CHUNKS_PER_TXN; beat_idx = beat_idx + 1) begin
            send_write_chunk(16'h3300 + beat_idx, beat_idx == CHUNKS_PER_TXN - 1);
            @(posedge clk);
            @(posedge clk);
        end

        if (!axi_wlast) $fatal(1, "expected axi_wlast on the final beat of the final chunk");

        @(negedge clk);
        req_type = READ;
        req_addr = 23'h654321;
        req_valid = 1'b1;
        @(posedge clk);
        @(negedge clk);
        req_valid = 1'b0;

        for (beat_idx = 0; beat_idx < TXN_DATA_WIDTH / HBM_DATA_WIDTH; beat_idx = beat_idx + 1) begin
            push_read_beat(8'h80 + beat_idx, beat_idx == (TXN_DATA_WIDTH / HBM_DATA_WIDTH) - 1);
            if (beat_idx[0] == 1'b1) begin
                @(posedge clk);
                if (!rdata_valid) $fatal(1, "expected chunk output after two read beats");
            end
        end

        if (!rdata_last) $fatal(1, "expected rdata_last on the final chunk");

        #20;
        $finish;
    end

endmodule
