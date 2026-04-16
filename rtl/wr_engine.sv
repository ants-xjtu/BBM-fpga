`timescale 1ns / 1ps

module wr_engine #(
    parameter N = 2,
    parameter HBM_ADDR_WIDTH_PER_AXI_PORT = 23,
    parameter HBM_DATA_WIDTH = 256,
    parameter TXN_DATA_WIDTH = 4096,
    parameter BURST_LENGTH = 4,
    parameter BURST_SIZE = 5,
    parameter STACK_WIDTH = 1,
    parameter AXI_PORT_WIDTH = 4,
    localparam AXI_ADDR_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + AXI_PORT_WIDTH + STACK_WIDTH + BURST_SIZE,
    localparam AXI_REQ_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + BURST_LENGTH + 1,
    parameter ENGINE_ID = 0,
    parameter STACK_ID = 0,
    parameter TCQ = 1
)(
    // axi clock and rst
    input clk,
    input rst_n,
    // signal for upper level
    input [AXI_REQ_WIDTH-1:0] req,
    input req_valid,
    output req_rdy,
    input [HBM_DATA_WIDTH-1:0] wdata,
    input wdata_last,
    input wdata_valid,
    output wdata_rdy,
    output [HBM_DATA_WIDTH-1:0] rdata,
    output rdata_last,
    output rdata_valid,
    input rdata_rdy,
    output wresp_valid,
    output [5:0] wresp_id,
    // AXI port signal
    output [AXI_ADDR_WIDTH-1:0] axi_awaddr,
    output axi_awvalid,
    output [5:0] axi_awid,
    input axi_awready,
    output [1:0] axi_awburst,
    output [2:0] axi_awsize,
    output [BURST_LENGTH-1:0] axi_awlen,
    output [HBM_DATA_WIDTH-1:0] axi_wdata,
    output [HBM_DATA_WIDTH/8-1:0] axi_wstrb,
    output axi_wlast,
    output axi_wvalid,
    input axi_wready,
    output axi_bready,
    input [5:0] axi_bid,
    input [1:0] axi_bresp,
    input axi_bvalid,
    output [AXI_ADDR_WIDTH-1:0] axi_araddr,
    output axi_arvalid,
    output [5:0] axi_arid,
    input axi_arready,
    output [1:0] axi_arburst,
    output [2:0] axi_arsize,
    output [BURST_LENGTH-1:0] axi_arlen,
    output axi_rready,
    input [5:0] axi_rid,
    input [HBM_DATA_WIDTH-1:0] axi_rdata,
    input [1:0] axi_rresp,
    input axi_rlast,
    input axi_rvalid,
    // start signal
    output reg running
);

    wire req_running;
    wire seg_data_running;
    wire seg_last_running;
    wire inte_data_running;
    wire inte_last_running;

    wire seg_data_rdy_in;
    wire seg_data_valid_out;
    wire [HBM_DATA_WIDTH-1:0] seg_data_out;
    wire seg_last_rdy_in;
    wire seg_last_valid_out;
    wire seg_last_data_out;
    wire seg_valid_in;
    wire seg_pair_valid;
    wire seg_rdy_out;

    wire inte_data_rdy_in;
    wire inte_data_valid_out;
    wire [HBM_DATA_WIDTH-1:0] inte_data_out;
    wire inte_last_rdy_in;
    wire inte_last_valid_out;
    wire inte_last_data_out;
    wire inte_valid_in;
    wire inte_pair_valid;
    wire inte_rdy_out;

    assign wresp_id = axi_bid;
    assign wresp_valid = axi_bvalid;

    assign axi_wstrb = ~0;
    assign axi_bready = 1'b1;

    assign wdata_rdy = seg_data_rdy_in & seg_last_rdy_in;
    assign seg_valid_in = wdata_valid & wdata_rdy;
    assign seg_pair_valid = seg_data_valid_out & seg_last_valid_out;
    assign seg_rdy_out = axi_wready & seg_pair_valid;
    assign axi_wdata = seg_data_out;
    assign axi_wlast = seg_last_data_out;
    assign axi_wvalid = seg_pair_valid;

    assign axi_rready = inte_data_rdy_in & inte_last_rdy_in;
    assign inte_valid_in = axi_rvalid & axi_rready;
    assign inte_pair_valid = inte_data_valid_out & inte_last_valid_out;
    assign inte_rdy_out = rdata_rdy & inte_pair_valid;
    assign rdata = inte_data_out;
    assign rdata_last = inte_last_data_out;
    assign rdata_valid = inte_pair_valid;

    always @(posedge clk) begin
        if (~rst_n) begin
            running <= #TCQ 1'b0;
        end
        else begin
            running <= #TCQ req_running &
                seg_data_running &
                seg_last_running &
                inte_data_running &
                inte_last_running;
        end
    end

    req2axi #(
        .HBM_ADDR_WIDTH_PER_AXI_PORT(HBM_ADDR_WIDTH_PER_AXI_PORT),
        .BURST_LENGTH(BURST_LENGTH),
        .BURST_SIZE(BURST_SIZE),
        .STACK_WIDTH(STACK_WIDTH),
        .STACK_ID(STACK_ID),
        .AXI_PORT_WIDTH(AXI_PORT_WIDTH),
        .ENGINE_ID(ENGINE_ID),
        .TCQ(TCQ)
    ) req2axi_i (
        .clk(clk),
        .rst_n(rst_n),
        .req_in(req),
        .valid_in(req_valid),
        .req_rdy(req_rdy),
        .axi_awaddr(axi_awaddr),
        .axi_awvalid(axi_awvalid),
        .axi_awid(axi_awid),
        .axi_awready(axi_awready),
        .axi_awburst(axi_awburst),
        .axi_awsize(axi_awsize),
        .axi_awlen(axi_awlen),
        .axi_araddr(axi_araddr),
        .axi_arvalid(axi_arvalid),
        .axi_arid(axi_arid),
        .axi_arready(axi_arready),
        .axi_arburst(axi_arburst),
        .axi_arsize(axi_arsize),
        .axi_arlen(axi_arlen),
        .running(req_running)
    );

    segmentation #(
        .N(1),
        .INPUT_DATA_WIDTH(HBM_DATA_WIDTH),
        .TCQ(TCQ)
    ) segmentation_data_i (
        .d_cnt(),
        .clk(clk),
        .rst_n(rst_n),
        .data_in(wdata),
        .valid_in(seg_valid_in),
        .rdy_in(seg_data_rdy_in),
        .data_out(seg_data_out),
        .last_out(),
        .valid_out(seg_data_valid_out),
        .rdy_out(seg_rdy_out),
        .running(seg_data_running)
    );

    segmentation #(
        .N(1),
        .INPUT_DATA_WIDTH(1),
        .TCQ(TCQ)
    ) segmentation_last_i (
        .d_cnt(),
        .clk(clk),
        .rst_n(rst_n),
        .data_in(wdata_last),
        .valid_in(seg_valid_in),
        .rdy_in(seg_last_rdy_in),
        .data_out(seg_last_data_out),
        .last_out(),
        .valid_out(seg_last_valid_out),
        .rdy_out(seg_rdy_out),
        .running(seg_last_running)
    );

    integration #(
        .N(1),
        .INPUT_DATA_WIDTH(HBM_DATA_WIDTH),
        .TCQ(TCQ)
    ) integration_data_i (
        .d_cnt(),
        .clk(clk),
        .rst_n(rst_n),
        .data_in(axi_rdata),
        .valid_in(inte_valid_in),
        .last_in(1'b1),
        .rdy_in(inte_data_rdy_in),
        .data_out(inte_data_out),
        .valid_out(inte_data_valid_out),
        .rdy_out(inte_rdy_out),
        .running(inte_data_running)
    );

    integration #(
        .N(1),
        .INPUT_DATA_WIDTH(1),
        .TCQ(TCQ)
    ) integration_last_i (
        .d_cnt(),
        .clk(clk),
        .rst_n(rst_n),
        .data_in(axi_rlast),
        .valid_in(inte_valid_in),
        .last_in(1'b1),
        .rdy_in(inte_last_rdy_in),
        .data_out(inte_last_data_out),
        .valid_out(inte_last_valid_out),
        .rdy_out(inte_rdy_out),
        .running(inte_last_running)
    );

endmodule
