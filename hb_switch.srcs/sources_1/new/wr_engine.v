`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 02/25/2025 03:14:55 PM
// Design Name: 
// Module Name: wr_engine
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module wr_engine #(
    parameter N = 4, // multiple between upper level data and HBM data, e.g. when N = 4 and HBM data is 256bits(32B), then upper level data is 1024bits(128B) 
    parameter ADDR_WIDTH = 28, // address width, 28b(256MB) per port
    parameter HBM_DATA_WIDTH = 256, // HBM data width: 256b -> 32B
    parameter USER_DATA_WIDTH = HBM_DATA_WIDTH * N, // upper level data width
    parameter CMD_WIDTH = 1, // one bit to differentiate read or write request
    parameter BURST_LENGTH = 4, // burst length (arlen/awlen), [0, 15]
    parameter BURST_SIZE = 5, // burst size (awsize/arsize), fixed 32 for HBM IP, i.e. 5 bits for 32
    parameter STACK_WIDTH = 1, // number of HBM stacks
    parameter PORT_WIDTH = 4, // number of HBM pesudo channels
    localparam AXI_ADDR_WIDTH = ADDR_WIDTH + PORT_WIDTH + STACK_WIDTH, // address used in AXI protocol
    localparam REQ_WIDTH = ADDR_WIDTH - BURST_SIZE + CMD_WIDTH + BURST_LENGTH, // lower 5 bits of address is always 0, due to HBM burst size (32B)
    parameter [PORT_WIDTH-1:0] ENGINE_ID = 0, // identify axi ports
    parameter [STACK_WIDTH-1:0] STACK_ID = 0, // identify stack
    parameter TCQ = 1
)(
    // axi clock and rst
    input clk, // should be synchonized to ACLK
    input rst_n, // low level effective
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
    // signal for upper level
    input [REQ_WIDTH-1:0] req, // request, bits [27:5] for address, bit 4 for req type (read/write), bit [3:0] for burst length
    input req_valid, // whether current request is valid
    output req_rdy, // whether upper level can send next request
    input [USER_DATA_WIDTH-1:0] wdata, // write data, which is composed of raw data and data strb. data send is sync to the write request 
    input wdata_valid, // whether current write data is valid
    output [USER_DATA_WIDTH-1:0] rdata, // read data returned from HBM
    output rdata_valid, // whether current read data is valid
    input rdata_rdy, // whether upper level can receive next read data
    output wresp_valid, // write response
    output wresp_id // write txn response id
    );

    reg [4:0] awid; // up to 32 write txn is allowed

    wire req_rdy_in;
    wire wdata_rdy_in;

    // write response signal
    assign wresp_id = axi_bid;
    assign wresp_valid = axi_bvalid;
    assign axi_bready = 1'b1;

    assign req_rdy = req_rdy_in && wdata_rdy_in;

    req2axi #(
        .ADDR_WIDTH(ADDR_WIDTH),
        .CMD_WIDTH(CMD_WIDTH),
        .BURST_LENGTH(BURST_LENGTH),
        .BURST_SIZE(BURST_SIZE),
        .STACK_WIDTH(STACK_WIDTH),
        .STACK_ID(STACK_ID),
        .PORT_WIDTH(PORT_WIDTH),
        .ENGINE_ID(ENGINE_ID),
        .TCQ(TCQ)
    ) req_2_axi (
        .clk(clk),
        .rst_n(rst_n),
        .req_in(req),
        .valid_in(req_valid),
        .req_rdy(req_rdy_in),
        .axi_awaddr(axi_awaddr),
        .axi_awvalid(axi_awvalid),
        .axi_awready(axi_awready),
        .axi_awid(axi_awid),
        .axi_awburst(axi_awburst),
        .axi_awlen(axi_awlen),
        .axi_awsize(axi_awsize),
        .axi_araddr(axi_araddr),
        .axi_arvalid(axi_arvalid),
        .axi_arready(axi_arready),
        .axi_arid(axi_arid),
        .axi_arburst(axi_arburst),
        .axi_arlen(axi_arlen),
        .axi_arsize(axi_arsize)
    );

    // seg mod on raw wdata
    segmentation #(
        .N(N),
        .INPUT_DATA_WIDTH(USER_DATA_WIDTH)
    ) seg_wdata (
        .clk(clk),
        .rst_n(rst_n),
        .data_in(wdata[USER_DATA_WIDTH-1:0]),
        .rdy_in(wdata_rdy_in),
        .valid_in(wdata_valid),
        .data_out(axi_wdata),
        .valid_out(axi_wvalid),
        .rdy_out(axi_wready),
        .last_out(axi_wlast)
    );

    // all 1 now for simpler
    assign axi_wstrb = {HBM_DATA_WIDTH{1'b1}};

    // int mod on rdata path
    Integration #(
        .N(N),
        .INPUT_DATA_WIDTH(HBM_DATA_WIDTH)
    ) int_rdata (
        .clk(clk),
        .rst_n(rst_n),
        .data_in(axi_rdata),
        .valid_in(axi_rvalid),
        .rdy_in(axi_rready),
        .last_in(axi_rlast),
        .data_out(rdata),
        .valid_out(rdata_valid),
        .rdy_out(rdata_rdy)
    );

endmodule
