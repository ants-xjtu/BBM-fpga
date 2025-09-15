`timescale 1ns / 1ps

module hbm_traffic_generator #(
    parameter string ACCESS_TYPE = "LINEAR",
    parameter string MODE = "READ",
    parameter BATCH_SIZE = 16, // in txn num
    parameter STRIDE = 0, // in txn num
    parameter TXN_DATA_WIDTH = 512,
    parameter HBM_DATA_WIDTH = 256,
    parameter HBM_ADDR_WIDTH_PER_AXI_PORT = 23,
    parameter REQ_TYPE_WIDTH = 1,
    parameter BURST_LENGTH = 4,
    parameter AXI_PORT_WIDTH = 4,
    parameter BURST_SIZE = 5,
    parameter STACK_WIDTH = 1,
    parameter PRBS_WIDTH = 23,
    parameter POLY_TAP0 = 18,
    parameter POLY_TAP1 = 23,
    parameter ID = 0,
    localparam REQ_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + REQ_TYPE_WIDTH + BURST_LENGTH,
    localparam AXI_ADDR_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + AXI_PORT_WIDTH + STACK_WIDTH + BURST_SIZE // address used in AXI protocol
) (
    // clock and reset
    input clk,
    input rst_n,
    // start traffic
    input start_traffic,
    input stop_traffic,
    // AXI port signal
    // write address channel
    output [AXI_ADDR_WIDTH-1:0] axi_awaddr,
    output axi_awvalid,
    output [5:0] axi_awid,
    input axi_awready,
    output [1:0] axi_awburst, // should be 2b'01 only
    output [2:0] axi_awsize, // should be 3b'101 only
    output [BURST_LENGTH-1:0] axi_awlen,
    // write data channel
    output [HBM_DATA_WIDTH-1:0] axi_wdata,
    output [HBM_DATA_WIDTH/8-1:0] axi_wstrb,
    output axi_wlast,
    output axi_wvalid,
    input axi_wready,
    // write response channel
    output axi_bready,
    input [5:0] axi_bid,
    input [1:0] axi_bresp,
    input axi_bvalid,
    // read address channel
    output [AXI_ADDR_WIDTH-1:0] axi_araddr,
    output axi_arvalid,
    output [5:0] axi_arid,
    input axi_arready,
    output [1:0] axi_arburst, // should be 2b'01 only
    output [2:0] axi_arsize, // should be 3'b101 only
    output [BURST_LENGTH-1:0] axi_arlen,
    // read data channel
    output axi_rready,
    input [5:0] axi_rid,
    input [HBM_DATA_WIDTH-1:0] axi_rdata,
    input [1:0] axi_rresp,
    input axi_rlast,
    input axi_rvalid,
    // PRBS
    input [PRBS_WIDTH-1:0] prbs_seed,
    // start signal
    output running,
    // debug
    output [63:0] d_w_cnt,
    output [63:0] d_aw_cnt
);
    
    localparam READ = 1'b0;
    localparam WRITE = 1'b1;

    localparam TXN_SIZE = TXN_DATA_WIDTH / HBM_DATA_WIDTH;

    localparam BIT_MASK = $clog2(BATCH_SIZE * TXN_SIZE);

    wire [BURST_LENGTH-1:0] burst_len;
    assign burst_len = TXN_SIZE - 1;

    reg [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] start_addr = 0;
    reg [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] addr = 0;
    reg [4:0] cnt = 0;
    reg req_type = WRITE;

    reg prbs_load_seed = 0;
    reg prbs_en = 0;
    wire [PRBS_WIDTH-1:0] prbs_out;

    reg [63:0] aw_cnt = 0;
    reg [63:0] w_cnt = 0;

    wire [REQ_WIDTH-1:0] req;
    reg req_valid;
    wire req_rdy;
    wire [TXN_DATA_WIDTH-1:0] wdata;
    wire wdata_valid;
    wire wdata_rdy;
    wire [TXN_DATA_WIDTH-1:0] rdata;
    wire rdata_valid;
    wire rdata_rdy;
    wire wresp_valid;
    wire [5:0] wresp_id;

    wire wr_engine_running;
    reg tg_running = 0;

    assign running = tg_running & wr_engine_running;

    // req
    assign req = {addr, req_type, burst_len};
    // wdata
    assign wdata = {TXN_DATA_WIDTH{1'b1}};
    assign wdata_valid = (w_cnt < aw_cnt) ? 1'b1 : 1'b0;
    // rdata
    assign rdata_rdy = 1;

    // debug
    assign d_addr = addr;
    assign d_cnt = cnt;
    assign d_prbs_out = prbs_out;
    assign d_w_cnt = w_cnt;
    assign d_aw_cnt = aw_cnt;

    generate
        if (ACCESS_TYPE == "RANDOM") begin
            prbs #(
                .PRBS_WIDTH(PRBS_WIDTH),
                .POLY_TAP0(POLY_TAP0),
                .POLY_TAP1(POLY_TAP1)
            ) prbs_i (
                .clk(clk),
                .rst_n(rst_n),
                .prbs_seed(prbs_seed),
                .prbs_load_seed(prbs_load_seed),
                .prbs_en(prbs_en),
                .prbs_out(prbs_out)
            );
        end
    endgenerate

    generate
        if (MODE == "READ") begin
            always @(posedge clk) begin
                if (~rst_n) begin
                    req_valid <= 0;
                    prbs_load_seed <= 1;
                    aw_cnt <= 0;
                    w_cnt <= 0;
                    tg_running <= 0;
                end
                else begin
                    req_type <= READ;
                    prbs_en <= 0;
                    tg_running <= 1;
                    if (start_traffic) begin
                        prbs_load_seed <= 0;
                        req_valid <= 1;
                        if (req_valid && req_rdy) begin
                            cnt <= cnt + 1;
                            addr <= addr + TXN_SIZE;
                            if (cnt == BATCH_SIZE - 1) begin
                                cnt <= 0;
                                if (ACCESS_TYPE == "LINEAR") begin
                                    addr <= start_addr + (STRIDE + 1) * (BATCH_SIZE * TXN_SIZE);
                                    start_addr <= start_addr + (STRIDE + 1) * (BATCH_SIZE * TXN_SIZE);
                                end
                                else begin
                                    prbs_en <= 1;
                                    addr <= {prbs_out[PRBS_WIDTH-1:BIT_MASK], {BIT_MASK{1'b0}}};
                                end
                            end
                        end
                    end
                    else if (stop_traffic) begin
                        req_valid <= 0;
                        aw_cnt <= 0;
                        w_cnt <= 0;
                    end
                end
            end
        end

        if (MODE == "WRITE") begin
            always @(posedge clk) begin
                if (~rst_n) begin
                    req_valid <= 0;
                    prbs_load_seed <= 1;
                    aw_cnt <= 0;
                    w_cnt <= 0;
                    tg_running <= 0;
                end
                else begin
                    tg_running <= 1;
                    req_type <= WRITE;
                    prbs_en <= 0;
                    if (start_traffic) begin
                        prbs_load_seed <= 0;
                        req_valid <= 1;
                        if (req_valid && req_rdy) begin
                            aw_cnt <= aw_cnt + 1;
                            cnt <= cnt + 1;
                            addr <= addr + TXN_SIZE;
                            if (cnt == BATCH_SIZE - 1) begin
                                cnt <= 0;
                                if (ACCESS_TYPE == "LINEAR") begin
                                    addr <= start_addr + (STRIDE + 1) * (BATCH_SIZE * TXN_SIZE);
                                    start_addr <= start_addr + (STRIDE + 1) * (BATCH_SIZE * TXN_SIZE);
                                end
                                else begin
                                    prbs_en <= 1;
                                    addr <= {prbs_out[PRBS_WIDTH-1:BIT_MASK], {BIT_MASK{1'b0}}};
                                end
                            end
                        end

                        if (wdata_valid && wdata_rdy) begin
                            w_cnt <= w_cnt + 1;
                        end
                    end
                    else if (stop_traffic) begin
                        req_valid <= 0;
                        aw_cnt <= 0;
                        w_cnt <= 0;
                    end
                end
            end
        end

        if (MODE == "WR") begin
            always @(posedge clk) begin
                if (~rst_n) begin
                    req_valid <= 0;
                    prbs_load_seed <= 1;
                    aw_cnt <= 0;
                    w_cnt <= 0;
                    tg_running <= 0;
                end
                else begin
                    tg_running <= 1;
                    prbs_en <= 0;
                    if (start_traffic) begin
                        prbs_load_seed <= 0;
                        req_valid <= 1;
                        if (req_valid && req_rdy) begin
                            if (req_type == WRITE) begin
                                aw_cnt <= aw_cnt + 1;
                            end
                            cnt <= cnt + 1;
                            addr <= addr + TXN_SIZE;
                            if (cnt == BATCH_SIZE - 1) begin
                                if (req_type == WRITE) begin
                                    req_type <= READ;
                                end
                                else begin
                                    req_type <= WRITE;
                                end
                                cnt <= 0;
                                if (ACCESS_TYPE == "LINEAR") begin
                                    addr <= start_addr + (STRIDE + 1) * (BATCH_SIZE * TXN_SIZE);
                                    start_addr <= start_addr + (STRIDE + 1) * (BATCH_SIZE * TXN_SIZE);
                                end
                                else begin
                                    prbs_en <= 1;
                                    addr <= {prbs_out[PRBS_WIDTH-1:BIT_MASK], {BIT_MASK{1'b0}}};
                                end
                            end
                        end

                        if (wdata_valid && wdata_rdy) begin
                            w_cnt <= w_cnt + 1;
                        end
                    end
                    else if (stop_traffic) begin
                        req_valid <= 0;
                        aw_cnt <= 0;
                        w_cnt <= 0;
                    end
                end
            end
        end
    endgenerate

    wr_engine #(
        .N(TXN_SIZE),
        .HBM_ADDR_WIDTH_PER_AXI_PORT(HBM_ADDR_WIDTH_PER_AXI_PORT),
        .HBM_DATA_WIDTH(HBM_DATA_WIDTH),
        .TXN_DATA_WIDTH(TXN_DATA_WIDTH),
        .REQ_TYPE_WIDTH(REQ_TYPE_WIDTH),
        .BURST_LENGTH(BURST_LENGTH),
        .BURST_SIZE(BURST_SIZE),
        .STACK_WIDTH(STACK_WIDTH),
        .AXI_PORT_WIDTH(AXI_PORT_WIDTH),
        .STACK_ID(0),
        .ENGINE_ID(ID)
    ) wr_engine_i (
        .clk(clk),
        .rst_n(rst_n),
        .req(req),
        .req_valid(req_valid),
        .req_rdy(req_rdy),
        .wdata(wdata),
        .wdata_valid(wdata_valid),
        .wdata_rdy(wdata_rdy),
        .rdata(rdata),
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
        .running(wr_engine_running)
    );
    
endmodule