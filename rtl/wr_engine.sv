`timescale 1ns / 1ps

module wr_engine #(
    parameter N = 2, // multiple between upper level data and HBM data, e.g. when N = 4 and HBM data is 256bits(32B), then upper level data is 1024bits(128B) 
    parameter HBM_ADDR_WIDTH_PER_AXI_PORT = 23, // address width, 28b(256MB) per port
    parameter HBM_DATA_WIDTH = 256, // HBM data width: 256b -> 32B
    parameter TXN_DATA_WIDTH = 4096, // data width of one txn
    parameter BURST_LENGTH = 4, // burst length (arlen/awlen), [0, 15]
    parameter BURST_SIZE = 5, // burst size (awsize/arsize), fixed 32 for HBM IP, i.e. 5 bits for 32
    parameter STACK_WIDTH = 1, // number of HBM stacks
    parameter AXI_PORT_WIDTH = 4, // number of HBM pesudo channels
    localparam AXI_ADDR_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + AXI_PORT_WIDTH + STACK_WIDTH + BURST_SIZE, // address used in AXI protocol
    localparam AXI_REQ_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + BURST_LENGTH + 1, // lower 5 bits of address is always 0, due to HBM burst size (32B)
    parameter ENGINE_ID = 0, // identify axi ports
    parameter STACK_ID = 0, // identify stack
    parameter TCQ = 1
)(
    // axi clock and rst
    input clk, // should be synchonized to ACLK
    input rst_n, // low level effective
    // signal for upper level
    input [AXI_REQ_WIDTH-1:0] req, // request, bits [27:5] for address, bit 4 for req type (read/write), bit [3:0] for burst length
    input req_valid, // whether current request is valid
    output req_rdy, // whether upper level can send next request
    input [TXN_DATA_WIDTH-1:0] wdata, // write data, which is packed in a txn
    input wdata_valid, // whether current write data is valid
    output wdata_rdy,
    output [TXN_DATA_WIDTH-1:0] rdata, // read data returned from HBM
    output rdata_valid, // whether current read data is valid
    input rdata_rdy, // whether upper level can receive next read data
    output wresp_valid, // write response
    output [5:0] wresp_id, // write txn response id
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
    // start signal
    output reg running
    );

    // write response signal
    assign wresp_id = axi_bid;
    assign wresp_valid = axi_bvalid;

    assign axi_wstrb = ~0;
    assign axi_bready = 1;

    // start signal
    wire req_running;
    wire seg_running;
    wire inte_running;

    always @(posedge clk) begin
        if (~rst_n) begin
            running <= #TCQ 0;
        end
        else begin
            running <= #TCQ req_running &
                seg_running &
                inte_running;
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
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // req in
        .req_in(req),
        .valid_in(req_valid),
        .req_rdy(req_rdy),
        // AXI ports
        // write address channel
        .axi_awaddr(axi_awaddr),
        .axi_awvalid(axi_awvalid),
        .axi_awid(axi_awid),
        .axi_awready(axi_awready),
        .axi_awburst(axi_awburst),
        .axi_awsize(axi_awsize),
        .axi_awlen(axi_awlen),
        // read address channel
        .axi_araddr(axi_araddr),
        .axi_arvalid(axi_arvalid),
        .axi_arid(axi_arid),
        .axi_arready(axi_arready),
        .axi_arburst(axi_arburst),
        .axi_arsize(axi_arsize),
        .axi_arlen(axi_arlen),
        // start signal
        .running(req_running)
    );

    segmentation #(
        .N(N),
        .INPUT_DATA_WIDTH(TXN_DATA_WIDTH),
        .TCQ(TCQ)
    ) segmentation_i (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // data input
        .data_in(wdata),
        .valid_in(wdata_valid),
        .rdy_in(wdata_rdy),
        // data output
        .data_out(axi_wdata),
        .last_out(axi_wlast),
        .valid_out(axi_wvalid),
        .rdy_out(axi_wready),
        // start signal
        .running(seg_running)
    );

    integration #(
        .N(N),
        .INPUT_DATA_WIDTH(HBM_DATA_WIDTH),
        .TCQ(TCQ)
    ) integration_i (
        .clk(clk),
        .rst_n(rst_n),
        .data_in(axi_rdata),
        .valid_in(axi_rvalid),
        .rdy_in(axi_rready),
        .last_in(axi_rlast),
        .data_out(rdata),
        .valid_out(rdata_valid),
        .rdy_out(rdata_rdy),
        .running(inte_running)
    );

endmodule
