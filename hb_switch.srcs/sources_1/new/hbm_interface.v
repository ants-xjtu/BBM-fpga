`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 04/07/2025 02:34:00 PM
// Design Name: 
// Module Name: hbm_interface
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


module hbm_interface # (
    parameter N = 4, 
    parameter ADDR_WIDTH = 28, // 28bits per port
    parameter HBM_DATA_WIDTH = 256,
    parameter USER_DATA_WIDTH = HBM_DATA_WIDTH * N,
    parameter CMD_WIDTH = 1, // one bit to differentiate read or write request
    parameter BURST_LENGTH = 4, // burst length (arlen/awlen), [0, 15]
    parameter BURST_SIZE = 5, // burst size (awsize/arsize), fixed 32 for HBM IP, i.e. 5 bits for 32
    localparam REQ_WIDTH = ADDR_WIDTH - BURST_SIZE + CMD_WIDTH + BURST_LENGTH
)(
    // hbm clock
    input HBM_REF_CLK_0,
    // port 0
    input clk_00,
    input rst_n_00,
    input [REQ_WIDTH-1:0] req_00, 
    input req_valid_00, 
    output req_rdy_00, 
    input [USER_DATA_WIDTH+USER_DATA_WIDTH/8-1:0] wdata_00,  
    input wdata_valid_00, 
    output [USER_DATA_WIDTH-1:0] rdata_00, 
    output rdata_valid_00, 
    input rdata_rdy_00, 
    output wresp_valid_00, 
    output wresp_id_00, 
    // port 1
    input clk_01,
    input rst_n_01,
    input [REQ_WIDTH-1:0] req_01, 
    input req_valid_01, 
    output req_rdy_01, 
    input [USER_DATA_WIDTH+USER_DATA_WIDTH/8-1:0] wdata_01,  
    input wdata_valid_01, 
    output [USER_DATA_WIDTH-1:0] rdata_01, 
    output rdata_valid_01, 
    input rdata_rdy_01, 
    output wresp_valid_01, 
    output wresp_id_01,   
    // port 2
    input clk_02,
    input rst_n_02,
    input [REQ_WIDTH-1:0] req_02, 
    input req_valid_02, 
    output req_rdy_02, 
    input [USER_DATA_WIDTH+USER_DATA_WIDTH/8-1:0] wdata_02,  
    input wdata_valid_02, 
    output [USER_DATA_WIDTH-1:0] rdata_02, 
    output rdata_valid_02, 
    input rdata_rdy_02, 
    output wresp_valid_02, 
    output wresp_id_02,
    // port 3
    input clk_03,
    input rst_n_03,
    input [REQ_WIDTH-1:0] req_03, 
    input req_valid_03, 
    output req_rdy_03, 
    input [USER_DATA_WIDTH+USER_DATA_WIDTH/8-1:0] wdata_03,  
    input wdata_valid_03, 
    output [USER_DATA_WIDTH-1:0] rdata_03, 
    output rdata_valid_03, 
    input rdata_rdy_03, 
    output wresp_valid_03, 
    output wresp_id_03,
    // port 4
    input clk_04,
    input rst_n_04,
    input [REQ_WIDTH-1:0] req_04, 
    input req_valid_04, 
    output req_rdy_04, 
    input [USER_DATA_WIDTH+USER_DATA_WIDTH/8-1:0] wdata_04,  
    input wdata_valid_04, 
    output [USER_DATA_WIDTH-1:0] rdata_04, 
    output rdata_valid_04, 
    input rdata_rdy_04, 
    output wresp_valid_04, 
    output wresp_id_04,
    // port 5
    input clk_05,
    input rst_n_05,
    input [REQ_WIDTH-1:0] req_05, 
    input req_valid_05, 
    output req_rdy_05, 
    input [USER_DATA_WIDTH+USER_DATA_WIDTH/8-1:0] wdata_05,  
    input wdata_valid_05, 
    output [USER_DATA_WIDTH-1:0] rdata_05, 
    output rdata_valid_05, 
    input rdata_rdy_05, 
    output wresp_valid_05, 
    output wresp_id_05,
    // port 6
    input clk_06,
    input rst_n_06,
    input [REQ_WIDTH-1:0] req_06, 
    input req_valid_06, 
    output req_rdy_06, 
    input [USER_DATA_WIDTH+USER_DATA_WIDTH/8-1:0] wdata_06,  
    input wdata_valid_06, 
    output [USER_DATA_WIDTH-1:0] rdata_06, 
    output rdata_valid_06, 
    input rdata_rdy_06,
    output wresp_valid_06, 
    output wresp_id_06,
    // port 7
    input clk_07,
    input rst_n_07,
    input [REQ_WIDTH-1:0] req_07, 
    input req_valid_07, 
    output req_rdy_07, 
    input [USER_DATA_WIDTH+USER_DATA_WIDTH/8-1:0] wdata_07,  
    input wdata_valid_07, 
    output [USER_DATA_WIDTH-1:0] rdata_07, 
    output rdata_valid_07, 
    input rdata_rdy_07, 
    output wresp_valid_07, 
    output wresp_id_07,
    // port 8
    input clk_08,
    input rst_n_08,
    input [REQ_WIDTH-1:0] req_08, 
    input req_valid_08, 
    output req_rdy_08, 
    input [USER_DATA_WIDTH+USER_DATA_WIDTH/8-1:0] wdata_08,  
    input wdata_valid_08, 
    output [USER_DATA_WIDTH-1:0] rdata_08, 
    output rdata_valid_08, 
    input rdata_rdy_08, 
    output wresp_valid_08, 
    output wresp_id_08,
    // port 9
    input clk_09,
    input rst_n_09,
    input [REQ_WIDTH-1:0] req_09, 
    input req_valid_09, 
    output req_rdy_09, 
    input [USER_DATA_WIDTH+USER_DATA_WIDTH/8-1:0] wdata_09,  
    input wdata_valid_09, 
    output [USER_DATA_WIDTH-1:0] rdata_09, 
    output rdata_valid_09, 
    input rdata_rdy_09, 
    output wresp_valid_09, 
    output wresp_id_09,
    // port 10
    input clk_10,
    input rst_n_10,
    input [REQ_WIDTH-1:0] req_10, 
    input req_valid_10, 
    output req_rdy_10, 
    input [USER_DATA_WIDTH+USER_DATA_WIDTH/8-1:0] wdata_10,  
    input wdata_valid_10, 
    output [USER_DATA_WIDTH-1:0] rdata_10, 
    output rdata_valid_10, 
    input rdata_rdy_10, 
    output wresp_valid_10, 
    output wresp_id_10,
    // port 11
    input clk_11,
    input rst_n_11,
    input [REQ_WIDTH-1:0] req_11, 
    input req_valid_11, 
    output req_rdy_11, 
    input [USER_DATA_WIDTH+USER_DATA_WIDTH/8-1:0] wdata_11,  
    input wdata_valid_11, 
    output [USER_DATA_WIDTH-1:0] rdata_11, 
    output rdata_valid_11, 
    input rdata_rdy_11, 
    output wresp_valid_11, 
    output wresp_id_11,
    // port 12
    input clk_12,
    input rst_n_12,
    input [REQ_WIDTH-1:0] req_12, 
    input req_valid_12, 
    output req_rdy_12, 
    input [USER_DATA_WIDTH+USER_DATA_WIDTH/8-1:0] wdata_12,  
    input wdata_valid_12, 
    output [USER_DATA_WIDTH-1:0] rdata_12, 
    output rdata_valid_12, 
    input rdata_rdy_12, 
    output wresp_valid_12, 
    output wresp_id_12,
    // port 13
    input clk_13,
    input rst_n_13,
    input [REQ_WIDTH-1:0] req_13, 
    input req_valid_13, 
    output req_rdy_13, 
    input [USER_DATA_WIDTH+USER_DATA_WIDTH/8-1:0] wdata_13,  
    input wdata_valid_13, 
    output [USER_DATA_WIDTH-1:0] rdata_13, 
    output rdata_valid_13, 
    input rdata_rdy_13, 
    output wresp_valid_13, 
    output wresp_id_13,
    // port 14
    input clk_14,
    input rst_n_14,
    input [REQ_WIDTH-1:0] req_14, 
    input req_valid_14, 
    output req_rdy_14, 
    input [USER_DATA_WIDTH+USER_DATA_WIDTH/8-1:0] wdata_14,  
    input wdata_valid_14, 
    output [USER_DATA_WIDTH-1:0] rdata_14, 
    output rdata_valid_14, 
    input rdata_rdy_14, 
    output wresp_valid_14, 
    output wresp_id_14,
    // port 15
    input clk_15,
    input rst_n_15,
    input [REQ_WIDTH-1:0] req_15, 
    input req_valid_15, 
    output req_rdy_15, 
    input [USER_DATA_WIDTH+USER_DATA_WIDTH/8-1:0] wdata_15,  
    input wdata_valid_15, 
    output [USER_DATA_WIDTH-1:0] rdata_15, 
    output rdata_valid_15, 
    input rdata_rdy_15, 
    output wresp_valid_15, 
    output wresp_id_15
    );

    localparam PORT_WIDTH = 4;
    localparam STACK_WIDTH = 1;
    localparam AXI_ADDR_WIDTH = ADDR_WIDTH + PORT_WIDTH + STACK_WIDTH; // address used in AXI protocol
    localparam TCQ = 1;

    // port 0 axi signals
    // write addr
    wire [AXI_ADDR_WIDTH-1:0] axi_00_awaddr;
    wire axi_00_awvalid;
    wire [3:0] axi_00_awlen;
    wire [1:0] axi_00_awburst;
    wire [5:0] axi_00_awid;
    wire [2:0] axi_00_awsize;
    wire axi_00_awready;
    // write data
    wire [HBM_DATA_WIDTH-1:0] axi_00_wdata;
    wire axi_00_wlast;
    wire [HBM_DATA_WIDTH/8-1:0] axi_00_wstrb;
    wire axi_00_wvalid;
    wire axi_00_wready;
    // write response
    wire axi_00_bready;
    wire [5:0] axi_00_bid;
    wire [1:0] axi_00_bresp;
    wire axi_00_bvalid;
    // read addr
    wire [AXI_ADDR_WIDTH-1:0] axi_00_araddr;
    wire axi_00_arvalid;
    wire [3:0] axi_00_arlen;
    wire [1:0] axi_00_arburst;
    wire [5:0] axi_00_arid;
    wire [2:0] axi_00_arsize;
    wire axi_00_arready;
    // read response
    wire axi_00_rready;
    wire [5:0] axi_00_rid;
    wire [HBM_DATA_WIDTH-1:0] axi_00_rdata;
    wire [1:0] axi_00_rresp;
    wire axi_00_rlast;
    wire axi_00_rvalid;

    // port 1 axi signals
    // write addr
    wire [AXI_ADDR_WIDTH-1:0] axi_01_awaddr;
    wire axi_01_awvalid;
    wire [3:0] axi_01_awlen;
    wire [1:0] axi_01_awburst;
    wire [5:0] axi_01_awid;
    wire [2:0] axi_01_awsize;
    wire axi_01_awready;
    // write data
    wire [HBM_DATA_WIDTH-1:0] axi_01_wdata;
    wire axi_01_wlast;
    wire [HBM_DATA_WIDTH/8-1:0] axi_01_wstrb;
    wire axi_01_wvalid;
    wire axi_01_wready;
    // write response
    wire axi_01_bready;
    wire [5:0] axi_01_bid;
    wire [1:0] axi_01_bresp;
    wire axi_01_bvalid;
    // read addr
    wire [AXI_ADDR_WIDTH-1:0] axi_01_araddr;
    wire axi_01_arvalid;
    wire [3:0] axi_01_arlen;
    wire [1:0] axi_01_arburst;
    wire [5:0] axi_01_arid;
    wire [2:0] axi_01_arsize;
    wire axi_01_arready;
    // read response
    wire axi_01_rready;
    wire [5:0] axi_01_rid;
    wire [HBM_DATA_WIDTH-1:0] axi_01_rdata;
    wire [1:0] axi_01_rresp;
    wire axi_01_rlast;
    wire axi_01_rvalid;

    // port 2 axi signals
    // write addr
    wire [AXI_ADDR_WIDTH-1:0] axi_02_awaddr;
    wire axi_02_awvalid;
    wire [3:0] axi_02_awlen;
    wire [1:0] axi_02_awburst;
    wire [5:0] axi_02_awid;
    wire [2:0] axi_02_awsize;
    wire axi_02_awready;
    // write data
    wire [HBM_DATA_WIDTH-1:0] axi_02_wdata;
    wire axi_02_wlast;
    wire [HBM_DATA_WIDTH/8-1:0] axi_02_wstrb;
    wire axi_02_wvalid;
    wire axi_02_wready;
    // write response
    wire axi_02_bready;
    wire [5:0] axi_02_bid;
    wire [1:0] axi_02_bresp;
    wire axi_02_bvalid;
    // read addr
    wire [AXI_ADDR_WIDTH-1:0] axi_02_araddr;
    wire axi_02_arvalid;
    wire [3:0] axi_02_arlen;
    wire [1:0] axi_02_arburst;
    wire [5:0] axi_02_arid;
    wire [2:0] axi_02_arsize;
    wire axi_02_arready;
    // read response
    wire axi_02_rready;
    wire [5:0] axi_02_rid;
    wire [HBM_DATA_WIDTH-1:0] axi_02_rdata;
    wire [1:0] axi_02_rresp;
    wire axi_02_rlast;
    wire axi_02_rvalid;

    // port 3 axi signals
    // write addr
    wire [AXI_ADDR_WIDTH-1:0] axi_03_awaddr;
    wire axi_03_awvalid;
    wire [3:0] axi_03_awlen;
    wire [1:0] axi_03_awburst;
    wire [5:0] axi_03_awid;
    wire [2:0] axi_03_awsize;
    wire axi_03_awready;
    // write data
    wire [HBM_DATA_WIDTH-1:0] axi_03_wdata;
    wire axi_03_wlast;
    wire [HBM_DATA_WIDTH/8-1:0] axi_03_wstrb;
    wire axi_03_wvalid;
    wire axi_03_wready;
    // write response
    wire axi_03_bready;
    wire [5:0] axi_03_bid;
    wire [1:0] axi_03_bresp;
    wire axi_03_bvalid;
    // read addr
    wire [AXI_ADDR_WIDTH-1:0] axi_03_araddr;
    wire axi_03_arvalid;
    wire [3:0] axi_03_arlen;
    wire [1:0] axi_03_arburst;
    wire [5:0] axi_03_arid;
    wire [2:0] axi_03_arsize;
    wire axi_03_arready;
    // read response
    wire axi_03_rready;
    wire [5:0] axi_03_rid;
    wire [HBM_DATA_WIDTH-1:0] axi_03_rdata;
    wire [1:0] axi_03_rresp;
    wire axi_03_rlast;
    wire axi_03_rvalid;

    // port 4 axi signals
    // write addr
    wire [AXI_ADDR_WIDTH-1:0] axi_04_awaddr;
    wire axi_04_awvalid;
    wire [3:0] axi_04_awlen;
    wire [1:0] axi_04_awburst;
    wire [5:0] axi_04_awid;
    wire [2:0] axi_04_awsize;
    wire axi_04_awready;
    // write data
    wire [HBM_DATA_WIDTH-1:0] axi_04_wdata;
    wire axi_04_wlast;
    wire [HBM_DATA_WIDTH/8-1:0] axi_04_wstrb;
    wire axi_04_wvalid;
    wire axi_04_wready;
    // write response
    wire axi_04_bready;
    wire [5:0] axi_04_bid;
    wire [1:0] axi_04_bresp;
    wire axi_04_bvalid;
    // read addr
    wire [AXI_ADDR_WIDTH-1:0] axi_04_araddr;
    wire axi_04_arvalid;
    wire [3:0] axi_04_arlen;
    wire [1:0] axi_04_arburst;
    wire [5:0] axi_04_arid;
    wire [2:0] axi_04_arsize;
    wire axi_04_arready;
    // read response
    wire axi_04_rready;
    wire [5:0] axi_04_rid;
    wire [HBM_DATA_WIDTH-1:0] axi_04_rdata;
    wire [1:0] axi_04_rresp;
    wire axi_04_rlast;
    wire axi_04_rvalid;

    // port 5 axi signals
    // write addr
    wire [AXI_ADDR_WIDTH-1:0] axi_05_awaddr;
    wire axi_05_awvalid;
    wire [3:0] axi_05_awlen;
    wire [1:0] axi_05_awburst;
    wire [5:0] axi_05_awid;
    wire [2:0] axi_05_awsize;
    wire axi_05_awready;
    // write data
    wire [HBM_DATA_WIDTH-1:0] axi_05_wdata;
    wire axi_05_wlast;
    wire [HBM_DATA_WIDTH/8-1:0] axi_05_wstrb;
    wire axi_05_wvalid;
    wire axi_05_wready;
    // write response
    wire axi_05_bready;
    wire [5:0] axi_05_bid;
    wire [1:0] axi_05_bresp;
    wire axi_05_bvalid;
    // read addr
    wire [AXI_ADDR_WIDTH-1:0] axi_05_araddr;
    wire axi_05_arvalid;
    wire [3:0] axi_05_arlen;
    wire [1:0] axi_05_arburst;
    wire [5:0] axi_05_arid;
    wire [2:0] axi_05_arsize;
    wire axi_05_arready;
    // read response
    wire axi_05_rready;
    wire [5:0] axi_05_rid;
    wire [HBM_DATA_WIDTH-1:0] axi_05_rdata;
    wire [1:0] axi_05_rresp;
    wire axi_05_rlast;
    wire axi_05_rvalid;

    // port 6 axi signals
    // write addr
    wire [AXI_ADDR_WIDTH-1:0] axi_06_awaddr;
    wire axi_06_awvalid;
    wire [3:0] axi_06_awlen;
    wire [1:0] axi_06_awburst;
    wire [5:0] axi_06_awid;
    wire [2:0] axi_06_awsize;
    wire axi_06_awready;
    // write data
    wire [HBM_DATA_WIDTH-1:0] axi_06_wdata;
    wire axi_06_wlast;
    wire [HBM_DATA_WIDTH/8-1:0] axi_06_wstrb;
    wire axi_06_wvalid;
    wire axi_06_wready;
    // write response
    wire axi_06_bready;
    wire [5:0] axi_06_bid;
    wire [1:0] axi_06_bresp;
    wire axi_06_bvalid;
    // read addr
    wire [AXI_ADDR_WIDTH-1:0] axi_06_araddr;
    wire axi_06_arvalid;
    wire [3:0] axi_06_arlen;
    wire [1:0] axi_06_arburst;
    wire [5:0] axi_06_arid;
    wire [2:0] axi_06_arsize;
    wire axi_06_arready;
    // read response
    wire axi_06_rready;
    wire [5:0] axi_06_rid;
    wire [HBM_DATA_WIDTH-1:0] axi_06_rdata;
    wire [1:0] axi_06_rresp;
    wire axi_06_rlast;
    wire axi_06_rvalid;

    // port 7 axi signals
    // write addr
    wire [AXI_ADDR_WIDTH-1:0] axi_07_awaddr;
    wire axi_07_awvalid;
    wire [3:0] axi_07_awlen;
    wire [1:0] axi_07_awburst;
    wire [5:0] axi_07_awid;
    wire [2:0] axi_07_awsize;
    wire axi_07_awready;
    // write data
    wire [HBM_DATA_WIDTH-1:0] axi_07_wdata;
    wire axi_07_wlast;
    wire [HBM_DATA_WIDTH/8-1:0] axi_07_wstrb;
    wire axi_07_wvalid;
    wire axi_07_wready;
    // write response
    wire axi_07_bready;
    wire [5:0] axi_07_bid;
    wire [1:0] axi_07_bresp;
    wire axi_07_bvalid;
    // read addr
    wire [AXI_ADDR_WIDTH-1:0] axi_07_araddr;
    wire axi_07_arvalid;
    wire [3:0] axi_07_arlen;
    wire [1:0] axi_07_arburst;
    wire [5:0] axi_07_arid;
    wire [2:0] axi_07_arsize;
    wire axi_07_arready;
    // read response
    wire axi_07_rready;
    wire [5:0] axi_07_rid;
    wire [HBM_DATA_WIDTH-1:0] axi_07_rdata;
    wire [1:0] axi_07_rresp;
    wire axi_07_rlast;
    wire axi_07_rvalid;

    // port 8 axi signals
    // write addr
    wire [AXI_ADDR_WIDTH-1:0] axi_08_awaddr;
    wire axi_08_awvalid;
    wire [3:0] axi_08_awlen;
    wire [1:0] axi_08_awburst;
    wire [5:0] axi_08_awid;
    wire [2:0] axi_08_awsize;
    wire axi_08_awready;
    // write data
    wire [HBM_DATA_WIDTH-1:0] axi_08_wdata;
    wire axi_08_wlast;
    wire [HBM_DATA_WIDTH/8-1:0] axi_08_wstrb;
    wire axi_08_wvalid;
    wire axi_08_wready;
    // write response
    wire axi_08_bready;
    wire [5:0] axi_08_bid;
    wire [1:0] axi_08_bresp;
    wire axi_08_bvalid;
    // read addr
    wire [AXI_ADDR_WIDTH-1:0] axi_08_araddr;
    wire axi_08_arvalid;
    wire [3:0] axi_08_arlen;
    wire [1:0] axi_08_arburst;
    wire [5:0] axi_08_arid;
    wire [2:0] axi_08_arsize;
    wire axi_08_arready;
    // read response
    wire axi_08_rready;
    wire [5:0] axi_08_rid;
    wire [HBM_DATA_WIDTH-1:0] axi_08_rdata;
    wire [1:0] axi_08_rresp;
    wire axi_08_rlast;
    wire axi_08_rvalid;

    // port 9 axi signals
    // write addr
    wire [AXI_ADDR_WIDTH-1:0] axi_09_awaddr;
    wire axi_09_awvalid;
    wire [3:0] axi_09_awlen;
    wire [1:0] axi_09_awburst;
    wire [5:0] axi_09_awid;
    wire [2:0] axi_09_awsize;
    wire axi_09_awready;
    // write data
    wire [HBM_DATA_WIDTH-1:0] axi_09_wdata;
    wire axi_09_wlast;
    wire [HBM_DATA_WIDTH/8-1:0] axi_09_wstrb;
    wire axi_09_wvalid;
    wire axi_09_wready;
    // write response
    wire axi_09_bready;
    wire [5:0] axi_09_bid;
    wire [1:0] axi_09_bresp;
    wire axi_09_bvalid;
    // read addr
    wire [AXI_ADDR_WIDTH-1:0] axi_09_araddr;
    wire axi_09_arvalid;
    wire [3:0] axi_09_arlen;
    wire [1:0] axi_09_arburst;
    wire [5:0] axi_09_arid;
    wire [2:0] axi_09_arsize;
    wire axi_09_arready;
    // read response
    wire axi_09_rready;
    wire [5:0] axi_09_rid;
    wire [HBM_DATA_WIDTH-1:0] axi_09_rdata;
    wire [1:0] axi_09_rresp;
    wire axi_09_rlast;
    wire axi_09_rvalid;

    // port 10 axi signals
    // write addr
    wire [AXI_ADDR_WIDTH-1:0] axi_10_awaddr;
    wire axi_10_awvalid;
    wire [3:0] axi_10_awlen;
    wire [1:0] axi_10_awburst;
    wire [5:0] axi_10_awid;
    wire [2:0] axi_10_awsize;
    wire axi_10_awready;
    // write data
    wire [HBM_DATA_WIDTH-1:0] axi_10_wdata;
    wire axi_10_wlast;
    wire [HBM_DATA_WIDTH/8-1:0] axi_10_wstrb;
    wire axi_10_wvalid;
    wire axi_10_wready;
    // write response
    wire axi_10_bready;
    wire [5:0] axi_10_bid;
    wire [1:0] axi_10_bresp;
    wire axi_10_bvalid;
    // read addr
    wire [AXI_ADDR_WIDTH-1:0] axi_10_araddr;
    wire axi_10_arvalid;
    wire [3:0] axi_10_arlen;
    wire [1:0] axi_10_arburst;
    wire [5:0] axi_10_arid;
    wire [2:0] axi_10_arsize;
    wire axi_10_arready;
    // read response
    wire axi_10_rready;
    wire [5:0] axi_10_rid;
    wire [HBM_DATA_WIDTH-1:0] axi_10_rdata;
    wire [1:0] axi_10_rresp;
    wire axi_10_rlast;
    wire axi_10_rvalid;

    // port 11 axi signals
    // write addr
    wire [AXI_ADDR_WIDTH-1:0] axi_11_awaddr;
    wire axi_11_awvalid;
    wire [3:0] axi_11_awlen;
    wire [1:0] axi_11_awburst;
    wire [5:0] axi_11_awid;
    wire [2:0] axi_11_awsize;
    wire axi_11_awready;
    // write data
    wire [HBM_DATA_WIDTH-1:0] axi_11_wdata;
    wire axi_11_wlast;
    wire [HBM_DATA_WIDTH/8-1:0] axi_11_wstrb;
    wire axi_11_wvalid;
    wire axi_11_wready;
    // write response
    wire axi_11_bready;
    wire [5:0] axi_11_bid;
    wire [1:0] axi_11_bresp;
    wire axi_11_bvalid;
    // read addr
    wire [AXI_ADDR_WIDTH-1:0] axi_11_araddr;
    wire axi_11_arvalid;
    wire [3:0] axi_11_arlen;
    wire [1:0] axi_11_arburst;
    wire [5:0] axi_11_arid;
    wire [2:0] axi_11_arsize;
    wire axi_11_arready;
    // read response
    wire axi_11_rready;
    wire [5:0] axi_11_rid;
    wire [HBM_DATA_WIDTH-1:0] axi_11_rdata;
    wire [1:0] axi_11_rresp;
    wire axi_11_rlast;
    wire axi_11_rvalid;

    // port 12 axi signals
    // write addr
    wire [AXI_ADDR_WIDTH-1:0] axi_12_awaddr;
    wire axi_12_awvalid;
    wire [3:0] axi_12_awlen;
    wire [1:0] axi_12_awburst;
    wire [5:0] axi_12_awid;
    wire [2:0] axi_12_awsize;
    wire axi_12_awready;
    // write data
    wire [HBM_DATA_WIDTH-1:0] axi_12_wdata;
    wire axi_12_wlast;
    wire [HBM_DATA_WIDTH/8-1:0] axi_12_wstrb;
    wire axi_12_wvalid;
    wire axi_12_wready;
    // write response
    wire axi_12_bready;
    wire [5:0] axi_12_bid;
    wire [1:0] axi_12_bresp;
    wire axi_12_bvalid;
    // read addr
    wire [AXI_ADDR_WIDTH-1:0] axi_12_araddr;
    wire axi_12_arvalid;
    wire [3:0] axi_12_arlen;
    wire [1:0] axi_12_arburst;
    wire [5:0] axi_12_arid;
    wire [2:0] axi_12_arsize;
    wire axi_12_arready;
    // read response
    wire axi_12_rready;
    wire [5:0] axi_12_rid;
    wire [HBM_DATA_WIDTH-1:0] axi_12_rdata;
    wire [1:0] axi_12_rresp;
    wire axi_12_rlast;
    wire axi_12_rvalid;

    // port 13 axi signals
    // write addr
    wire [AXI_ADDR_WIDTH-1:0] axi_13_awaddr;
    wire axi_13_awvalid;
    wire [3:0] axi_13_awlen;
    wire [1:0] axi_13_awburst;
    wire [5:0] axi_13_awid;
    wire [2:0] axi_13_awsize;
    wire axi_13_awready;
    // write data
    wire [HBM_DATA_WIDTH-1:0] axi_13_wdata;
    wire axi_13_wlast;
    wire [HBM_DATA_WIDTH/8-1:0] axi_13_wstrb;
    wire axi_13_wvalid;
    wire axi_13_wready;
    // write response
    wire axi_13_bready;
    wire [5:0] axi_13_bid;
    wire [1:0] axi_13_bresp;
    wire axi_13_bvalid;
    // read addr
    wire [AXI_ADDR_WIDTH-1:0] axi_13_araddr;
    wire axi_13_arvalid;
    wire [3:0] axi_13_arlen;
    wire [1:0] axi_13_arburst;
    wire [5:0] axi_13_arid;
    wire [2:0] axi_13_arsize;
    wire axi_13_arready;
    // read response
    wire axi_13_rready;
    wire [5:0] axi_13_rid;
    wire [HBM_DATA_WIDTH-1:0] axi_13_rdata;
    wire [1:0] axi_13_rresp;
    wire axi_13_rlast;
    wire axi_13_rvalid;

    // port 14 axi signals
    // write addr
    wire [AXI_ADDR_WIDTH-1:0] axi_14_awaddr;
    wire axi_14_awvalid;
    wire [3:0] axi_14_awlen;
    wire [1:0] axi_14_awburst;
    wire [5:0] axi_14_awid;
    wire [2:0] axi_14_awsize;
    wire axi_14_awready;
    // write data
    wire [HBM_DATA_WIDTH-1:0] axi_14_wdata;
    wire axi_14_wlast;
    wire [HBM_DATA_WIDTH/8-1:0] axi_14_wstrb;
    wire axi_14_wvalid;
    wire axi_14_wready;
    // write response
    wire axi_14_bready;
    wire [5:0] axi_14_bid;
    wire [1:0] axi_14_bresp;
    wire axi_14_bvalid;
    // read addr
    wire [AXI_ADDR_WIDTH-1:0] axi_14_araddr;
    wire axi_14_arvalid;
    wire [3:0] axi_14_arlen;
    wire [1:0] axi_14_arburst;
    wire [5:0] axi_14_arid;
    wire [2:0] axi_14_arsize;
    wire axi_14_arready;
    // read response
    wire axi_14_rready;
    wire [5:0] axi_14_rid;
    wire [HBM_DATA_WIDTH-1:0] axi_14_rdata;
    wire [1:0] axi_14_rresp;
    wire axi_14_rlast;
    wire axi_14_rvalid;

    // port 15 axi signals
    // write addr
    wire [AXI_ADDR_WIDTH-1:0] axi_15_awaddr;
    wire axi_15_awvalid;
    wire [3:0] axi_15_awlen;
    wire [1:0] axi_15_awburst;
    wire [5:0] axi_15_awid;
    wire [2:0] axi_15_awsize;
    wire axi_15_awready;
    // write data
    wire [HBM_DATA_WIDTH-1:0] axi_15_wdata;
    wire axi_15_wlast;
    wire [HBM_DATA_WIDTH/8-1:0] axi_15_wstrb;
    wire axi_15_wvalid;
    wire axi_15_wready;
    // write response
    wire axi_15_bready;
    wire [5:0] axi_15_bid;
    wire [1:0] axi_15_bresp;
    wire axi_15_bvalid;
    // read addr
    wire [AXI_ADDR_WIDTH-1:0] axi_15_araddr;
    wire axi_15_arvalid;
    wire [3:0] axi_15_arlen;
    wire [1:0] axi_15_arburst;
    wire [5:0] axi_15_arid;
    wire [2:0] axi_15_arsize;
    wire axi_15_arready;
    // read response
    wire axi_15_rready;
    wire [5:0] axi_15_rid;
    wire [HBM_DATA_WIDTH-1:0] axi_15_rdata;
    wire [1:0] axi_15_rresp;
    wire axi_15_rlast;
    wire axi_15_rvalid;

    // port 0 engine
    wr_engine # (
        .N(N),
        .ADDR_WIDTH(ADDR_WIDTH),
        .HBM_DATA_WIDTH(HBM_DATA_WIDTH),
        .USER_DATA_WIDTH(USER_DATA_WIDTH),
        .CMD_WIDTH(CMD_WIDTH),
        .BURST_SIZE(BURST_SIZE),
        .BURST_LENGTH(BURST_LENGTH),
        .PORT_WIDTH(PORT_WIDTH),
        .STACK_WIDTH(STACK_WIDTH),
        .ENGINE_ID(0),
        .STACK_ID(0),
        .TCQ(TCQ)
    ) wr_eng_00 (
        .clk(clk_00),
        .rst_n(rst_n_00),
        .req(req_00),
        .req_valid(req_valid_00),
        .req_rdy(req_rdy_00),
        .wdata(wdata_00),
        .wdata_valid(wdata_valid_00),
        .rdata(rdata_00),
        .rdata_valid(rdata_valid_00),
        .rdata_rdy(rdata_rdy_00),
        .wresp_valid(wresp_valid_00),
        .wresp_id(wresp_id_00),
        .axi_awaddr(axi_00_awaddr),
        .axi_awvalid(axi_00_awvalid),
        .axi_awready(axi_00_awready),
        .axi_awid(axi_00_awid),
        .axi_awburst(axi_00_awburst),
        .axi_awsize(axi_00_awsize),
        .axi_awlen(axi_00_awlen),
        .axi_araddr(axi_00_araddr),
        .axi_arvalid(axi_00_arvalid),
        .axi_arready(axi_00_arready),
        .axi_arid(axi_00_arid),
        .axi_arburst(axi_00_arburst),
        .axi_arsize(axi_00_arsize),
        .axi_arlen(axi_00_arlen),
        .axi_wdata(axi_00_wdata),
        .axi_wstrb(axi_00_wstrb),
        .axi_wlast(axi_00_wlast),
        .axi_wvalid(axi_00_wvalid),
        .axi_wready(axi_00_wready),
        .axi_bready(axi_00_bready),
        .axi_bid(axi_00_bid),
        .axi_bresp(axi_00_bresp),
        .axi_bvalid(axi_00_bvalid),
        .axi_rready(axi_00_rready),
        .axi_rid(axi_00_rid),
        .axi_rdata(axi_00_rdata),
        .axi_rresp(axi_00_rresp),
        .axi_rlast(axi_00_rlast),
        .axi_rvalid(axi_00_rvalid)
    );

    // port 1 engine
    wr_engine # (
        .N(N),
        .ADDR_WIDTH(ADDR_WIDTH),
        .HBM_DATA_WIDTH(HBM_DATA_WIDTH),
        .USER_DATA_WIDTH(USER_DATA_WIDTH),
        .CMD_WIDTH(CMD_WIDTH),
        .BURST_SIZE(BURST_SIZE),
        .BURST_LENGTH(BURST_LENGTH),
        .PORT_WIDTH(PORT_WIDTH),
        .STACK_WIDTH(STACK_WIDTH),
        .ENGINE_ID(0),
        .STACK_ID(0),
        .TCQ(TCQ)
    ) wr_eng_01 (
        .clk(clk_01),
        .rst_n(rst_n_01),
        .req(req_01),
        .req_valid(req_valid_01),
        .req_rdy(req_rdy_01),
        .wdata(wdata_01),
        .wdata_valid(wdata_valid_01),
        .rdata(rdata_01),
        .rdata_valid(rdata_valid_01),
        .rdata_rdy(rdata_rdy_01),
        .wresp_valid(wresp_valid_01),
        .wresp_id(wresp_id_01),
        .axi_awaddr(axi_01_awaddr),
        .axi_awvalid(axi_01_awvalid),
        .axi_awready(axi_01_awready),
        .axi_awid(axi_01_awid),
        .axi_awburst(axi_01_awburst),
        .axi_awsize(axi_01_awsize),
        .axi_awlen(axi_01_awlen),
        .axi_araddr(axi_01_araddr),
        .axi_arvalid(axi_01_arvalid),
        .axi_arready(axi_01_arready),
        .axi_arid(axi_01_arid),
        .axi_arburst(axi_01_arburst),
        .axi_arsize(axi_01_arsize),
        .axi_arlen(axi_01_arlen),
        .axi_wdata(axi_01_wdata),
        .axi_wstrb(axi_01_wstrb),
        .axi_wlast(axi_01_wlast),
        .axi_wvalid(axi_01_wvalid),
        .axi_wready(axi_01_wready),
        .axi_bready(axi_01_bready),
        .axi_bid(axi_01_bid),
        .axi_bresp(axi_01_bresp),
        .axi_bvalid(axi_01_bvalid),
        .axi_rready(axi_01_rready),
        .axi_rid(axi_01_rid),
        .axi_rdata(axi_01_rdata),
        .axi_rresp(axi_01_rresp),
        .axi_rlast(axi_01_rlast),
        .axi_rvalid(axi_01_rvalid)
    );

    // port 2 engine
    wr_engine # (
        .N(N),
        .ADDR_WIDTH(ADDR_WIDTH),
        .HBM_DATA_WIDTH(HBM_DATA_WIDTH),
        .USER_DATA_WIDTH(USER_DATA_WIDTH),
        .CMD_WIDTH(CMD_WIDTH),
        .BURST_SIZE(BURST_SIZE),
        .BURST_LENGTH(BURST_LENGTH),
        .PORT_WIDTH(PORT_WIDTH),
        .STACK_WIDTH(STACK_WIDTH),
        .ENGINE_ID(0),
        .STACK_ID(0),
        .TCQ(TCQ)
    ) wr_eng_02 (
        .clk(clk_02),
        .rst_n(rst_n_02),
        .req(req_02),
        .req_valid(req_valid_02),
        .req_rdy(req_rdy_02),
        .wdata(wdata_02),
        .wdata_valid(wdata_valid_02),
        .rdata(rdata_02),
        .rdata_valid(rdata_valid_02),
        .rdata_rdy(rdata_rdy_02),
        .wresp_valid(wresp_valid_02),
        .wresp_id(wresp_id_02),
        .axi_awaddr(axi_02_awaddr),
        .axi_awvalid(axi_02_awvalid),
        .axi_awready(axi_02_awready),
        .axi_awid(axi_02_awid),
        .axi_awburst(axi_02_awburst),
        .axi_awsize(axi_02_awsize),
        .axi_awlen(axi_02_awlen),
        .axi_araddr(axi_02_araddr),
        .axi_arvalid(axi_02_arvalid),
        .axi_arready(axi_02_arready),
        .axi_arid(axi_02_arid),
        .axi_arburst(axi_02_arburst),
        .axi_arsize(axi_02_arsize),
        .axi_arlen(axi_02_arlen),
        .axi_wdata(axi_02_wdata),
        .axi_wstrb(axi_02_wstrb),
        .axi_wlast(axi_02_wlast),
        .axi_wvalid(axi_02_wvalid),
        .axi_wready(axi_02_wready),
        .axi_bready(axi_02_bready),
        .axi_bid(axi_02_bid),
        .axi_bresp(axi_02_bresp),
        .axi_bvalid(axi_02_bvalid),
        .axi_rready(axi_02_rready),
        .axi_rid(axi_02_rid),
        .axi_rdata(axi_02_rdata),
        .axi_rresp(axi_02_rresp),
        .axi_rlast(axi_02_rlast),
        .axi_rvalid(axi_02_rvalid)
    );

    // port 3 engine
    wr_engine # (
        .N(N),
        .ADDR_WIDTH(ADDR_WIDTH),
        .HBM_DATA_WIDTH(HBM_DATA_WIDTH),
        .USER_DATA_WIDTH(USER_DATA_WIDTH),
        .CMD_WIDTH(CMD_WIDTH),
        .BURST_SIZE(BURST_SIZE),
        .BURST_LENGTH(BURST_LENGTH),
        .PORT_WIDTH(PORT_WIDTH),
        .STACK_WIDTH(STACK_WIDTH),
        .ENGINE_ID(0),
        .STACK_ID(0),
        .TCQ(TCQ)
    ) wr_eng_03 (
        .clk(clk_03),
        .rst_n(rst_n_03),
        .req(req_03),
        .req_valid(req_valid_03),
        .req_rdy(req_rdy_03),
        .wdata(wdata_03),
        .wdata_valid(wdata_valid_03),
        .rdata(rdata_03),
        .rdata_valid(rdata_valid_03),
        .rdata_rdy(rdata_rdy_03),
        .wresp_valid(wresp_valid_03),
        .wresp_id(wresp_id_03),
        .axi_awaddr(axi_03_awaddr),
        .axi_awvalid(axi_03_awvalid),
        .axi_awready(axi_03_awready),
        .axi_awid(axi_03_awid),
        .axi_awburst(axi_03_awburst),
        .axi_awsize(axi_03_awsize),
        .axi_awlen(axi_03_awlen),
        .axi_araddr(axi_03_araddr),
        .axi_arvalid(axi_03_arvalid),
        .axi_arready(axi_03_arready),
        .axi_arid(axi_03_arid),
        .axi_arburst(axi_03_arburst),
        .axi_arsize(axi_03_arsize),
        .axi_arlen(axi_03_arlen),
        .axi_wdata(axi_03_wdata),
        .axi_wstrb(axi_03_wstrb),
        .axi_wlast(axi_03_wlast),
        .axi_wvalid(axi_03_wvalid),
        .axi_wready(axi_03_wready),
        .axi_bready(axi_03_bready),
        .axi_bid(axi_03_bid),
        .axi_bresp(axi_03_bresp),
        .axi_bvalid(axi_03_bvalid),
        .axi_rready(axi_03_rready),
        .axi_rid(axi_03_rid),
        .axi_rdata(axi_03_rdata),
        .axi_rresp(axi_03_rresp),
        .axi_rlast(axi_03_rlast),
        .axi_rvalid(axi_03_rvalid)
    );

    // port 4 engine
    wr_engine # (
        .N(N),
        .ADDR_WIDTH(ADDR_WIDTH),
        .HBM_DATA_WIDTH(HBM_DATA_WIDTH),
        .USER_DATA_WIDTH(USER_DATA_WIDTH),
        .CMD_WIDTH(CMD_WIDTH),
        .BURST_SIZE(BURST_SIZE),
        .BURST_LENGTH(BURST_LENGTH),
        .PORT_WIDTH(PORT_WIDTH),
        .STACK_WIDTH(STACK_WIDTH),
        .ENGINE_ID(0),
        .STACK_ID(0),
        .TCQ(TCQ)
    ) wr_eng_04 (
        .clk(clk_04),
        .rst_n(rst_n_04),
        .req(req_04),
        .req_valid(req_valid_04),
        .req_rdy(req_rdy_04),
        .wdata(wdata_04),
        .wdata_valid(wdata_valid_04),
        .rdata(rdata_04),
        .rdata_valid(rdata_valid_04),
        .rdata_rdy(rdata_rdy_04),
        .wresp_valid(wresp_valid_04),
        .wresp_id(wresp_id_04),
        .axi_awaddr(axi_04_awaddr),
        .axi_awvalid(axi_04_awvalid),
        .axi_awready(axi_04_awready),
        .axi_awid(axi_04_awid),
        .axi_awburst(axi_04_awburst),
        .axi_awsize(axi_04_awsize),
        .axi_awlen(axi_04_awlen),
        .axi_araddr(axi_04_araddr),
        .axi_arvalid(axi_04_arvalid),
        .axi_arready(axi_04_arready),
        .axi_arid(axi_04_arid),
        .axi_arburst(axi_04_arburst),
        .axi_arsize(axi_04_arsize),
        .axi_arlen(axi_04_arlen),
        .axi_wdata(axi_04_wdata),
        .axi_wstrb(axi_04_wstrb),
        .axi_wlast(axi_04_wlast),
        .axi_wvalid(axi_04_wvalid),
        .axi_wready(axi_04_wready),
        .axi_bready(axi_04_bready),
        .axi_bid(axi_04_bid),
        .axi_bresp(axi_04_bresp),
        .axi_bvalid(axi_04_bvalid),
        .axi_rready(axi_04_rready),
        .axi_rid(axi_04_rid),
        .axi_rdata(axi_04_rdata),
        .axi_rresp(axi_04_rresp),
        .axi_rlast(axi_04_rlast),
        .axi_rvalid(axi_04_rvalid)
    );

    // port 5 engine
    wr_engine # (
        .N(N),
        .ADDR_WIDTH(ADDR_WIDTH),
        .HBM_DATA_WIDTH(HBM_DATA_WIDTH),
        .USER_DATA_WIDTH(USER_DATA_WIDTH),
        .CMD_WIDTH(CMD_WIDTH),
        .BURST_SIZE(BURST_SIZE),
        .BURST_LENGTH(BURST_LENGTH),
        .PORT_WIDTH(PORT_WIDTH),
        .STACK_WIDTH(STACK_WIDTH),
        .ENGINE_ID(0),
        .STACK_ID(0),
        .TCQ(TCQ)
    ) wr_eng_05 (
        .clk(clk_05),
        .rst_n(rst_n_05),
        .req(req_05),
        .req_valid(req_valid_05),
        .req_rdy(req_rdy_05),
        .wdata(wdata_05),
        .wdata_valid(wdata_valid_05),
        .rdata(rdata_05),
        .rdata_valid(rdata_valid_05),
        .rdata_rdy(rdata_rdy_05),
        .wresp_valid(wresp_valid_05),
        .wresp_id(wresp_id_05),
        .axi_awaddr(axi_05_awaddr),
        .axi_awvalid(axi_05_awvalid),
        .axi_awready(axi_05_awready),
        .axi_awid(axi_05_awid),
        .axi_awburst(axi_05_awburst),
        .axi_awsize(axi_05_awsize),
        .axi_awlen(axi_05_awlen),
        .axi_araddr(axi_05_araddr),
        .axi_arvalid(axi_05_arvalid),
        .axi_arready(axi_05_arready),
        .axi_arid(axi_05_arid),
        .axi_arburst(axi_05_arburst),
        .axi_arsize(axi_05_arsize),
        .axi_arlen(axi_05_arlen),
        .axi_wdata(axi_05_wdata),
        .axi_wstrb(axi_05_wstrb),
        .axi_wlast(axi_05_wlast),
        .axi_wvalid(axi_05_wvalid),
        .axi_wready(axi_05_wready),
        .axi_bready(axi_05_bready),
        .axi_bid(axi_05_bid),
        .axi_bresp(axi_05_bresp),
        .axi_bvalid(axi_05_bvalid),
        .axi_rready(axi_05_rready),
        .axi_rid(axi_05_rid),
        .axi_rdata(axi_05_rdata),
        .axi_rresp(axi_05_rresp),
        .axi_rlast(axi_05_rlast),
        .axi_rvalid(axi_05_rvalid)
    );

    // port 6 engine
    wr_engine # (
        .N(N),
        .ADDR_WIDTH(ADDR_WIDTH),
        .HBM_DATA_WIDTH(HBM_DATA_WIDTH),
        .USER_DATA_WIDTH(USER_DATA_WIDTH),
        .CMD_WIDTH(CMD_WIDTH),
        .BURST_SIZE(BURST_SIZE),
        .BURST_LENGTH(BURST_LENGTH),
        .PORT_WIDTH(PORT_WIDTH),
        .STACK_WIDTH(STACK_WIDTH),
        .ENGINE_ID(0),
        .STACK_ID(0),
        .TCQ(TCQ)
    ) wr_eng_06 (
        .clk(clk_06),
        .rst_n(rst_n_06),
        .req(req_06),
        .req_valid(req_valid_06),
        .req_rdy(req_rdy_06),
        .wdata(wdata_06),
        .wdata_valid(wdata_valid_06),
        .rdata(rdata_06),
        .rdata_valid(rdata_valid_06),
        .rdata_rdy(rdata_rdy_06),
        .wresp_valid(wresp_valid_06),
        .wresp_id(wresp_id_06),
        .axi_awaddr(axi_06_awaddr),
        .axi_awvalid(axi_06_awvalid),
        .axi_awready(axi_06_awready),
        .axi_awid(axi_06_awid),
        .axi_awburst(axi_06_awburst),
        .axi_awsize(axi_06_awsize),
        .axi_awlen(axi_06_awlen),
        .axi_araddr(axi_06_araddr),
        .axi_arvalid(axi_06_arvalid),
        .axi_arready(axi_06_arready),
        .axi_arid(axi_06_arid),
        .axi_arburst(axi_06_arburst),
        .axi_arsize(axi_06_arsize),
        .axi_arlen(axi_06_arlen),
        .axi_wdata(axi_06_wdata),
        .axi_wstrb(axi_06_wstrb),
        .axi_wlast(axi_06_wlast),
        .axi_wvalid(axi_06_wvalid),
        .axi_wready(axi_06_wready),
        .axi_bready(axi_06_bready),
        .axi_bid(axi_06_bid),
        .axi_bresp(axi_06_bresp),
        .axi_bvalid(axi_06_bvalid),
        .axi_rready(axi_06_rready),
        .axi_rid(axi_06_rid),
        .axi_rdata(axi_06_rdata),
        .axi_rresp(axi_06_rresp),
        .axi_rlast(axi_06_rlast),
        .axi_rvalid(axi_06_rvalid)
    );

    // port 7 engine
    wr_engine # (
        .N(N),
        .ADDR_WIDTH(ADDR_WIDTH),
        .HBM_DATA_WIDTH(HBM_DATA_WIDTH),
        .USER_DATA_WIDTH(USER_DATA_WIDTH),
        .CMD_WIDTH(CMD_WIDTH),
        .BURST_SIZE(BURST_SIZE),
        .BURST_LENGTH(BURST_LENGTH),
        .PORT_WIDTH(PORT_WIDTH),
        .STACK_WIDTH(STACK_WIDTH),
        .ENGINE_ID(0),
        .STACK_ID(0),
        .TCQ(TCQ)
    ) wr_eng_07 (
        .clk(clk_07),
        .rst_n(rst_n_07),
        .req(req_07),
        .req_valid(req_valid_07),
        .req_rdy(req_rdy_07),
        .wdata(wdata_07),
        .wdata_valid(wdata_valid_07),
        .rdata(rdata_07),
        .rdata_valid(rdata_valid_07),
        .rdata_rdy(rdata_rdy_07),
        .wresp_valid(wresp_valid_07),
        .wresp_id(wresp_id_07),
        .axi_awaddr(axi_07_awaddr),
        .axi_awvalid(axi_07_awvalid),
        .axi_awready(axi_07_awready),
        .axi_awid(axi_07_awid),
        .axi_awburst(axi_07_awburst),
        .axi_awsize(axi_07_awsize),
        .axi_awlen(axi_07_awlen),
        .axi_araddr(axi_07_araddr),
        .axi_arvalid(axi_07_arvalid),
        .axi_arready(axi_07_arready),
        .axi_arid(axi_07_arid),
        .axi_arburst(axi_07_arburst),
        .axi_arsize(axi_07_arsize),
        .axi_arlen(axi_07_arlen),
        .axi_wdata(axi_07_wdata),
        .axi_wstrb(axi_07_wstrb),
        .axi_wlast(axi_07_wlast),
        .axi_wvalid(axi_07_wvalid),
        .axi_wready(axi_07_wready),
        .axi_bready(axi_07_bready),
        .axi_bid(axi_07_bid),
        .axi_bresp(axi_07_bresp),
        .axi_bvalid(axi_07_bvalid),
        .axi_rready(axi_07_rready),
        .axi_rid(axi_07_rid),
        .axi_rdata(axi_07_rdata),
        .axi_rresp(axi_07_rresp),
        .axi_rlast(axi_07_rlast),
        .axi_rvalid(axi_07_rvalid)
    );

    // port 8 engine
    wr_engine # (
        .N(N),
        .ADDR_WIDTH(ADDR_WIDTH),
        .HBM_DATA_WIDTH(HBM_DATA_WIDTH),
        .USER_DATA_WIDTH(USER_DATA_WIDTH),
        .CMD_WIDTH(CMD_WIDTH),
        .BURST_SIZE(BURST_SIZE),
        .BURST_LENGTH(BURST_LENGTH),
        .PORT_WIDTH(PORT_WIDTH),
        .STACK_WIDTH(STACK_WIDTH),
        .ENGINE_ID(0),
        .STACK_ID(0),
        .TCQ(TCQ)
    ) wr_eng_08 (
        .clk(clk_08),
        .rst_n(rst_n_08),
        .req(req_08),
        .req_valid(req_valid_08),
        .req_rdy(req_rdy_08),
        .wdata(wdata_08),
        .wdata_valid(wdata_valid_08),
        .rdata(rdata_08),
        .rdata_valid(rdata_valid_08),
        .rdata_rdy(rdata_rdy_08),
        .wresp_valid(wresp_valid_08),
        .wresp_id(wresp_id_08),
        .axi_awaddr(axi_08_awaddr),
        .axi_awvalid(axi_08_awvalid),
        .axi_awready(axi_08_awready),
        .axi_awid(axi_08_awid),
        .axi_awburst(axi_08_awburst),
        .axi_awsize(axi_08_awsize),
        .axi_awlen(axi_08_awlen),
        .axi_araddr(axi_08_araddr),
        .axi_arvalid(axi_08_arvalid),
        .axi_arready(axi_08_arready),
        .axi_arid(axi_08_arid),
        .axi_arburst(axi_08_arburst),
        .axi_arsize(axi_08_arsize),
        .axi_arlen(axi_08_arlen),
        .axi_wdata(axi_08_wdata),
        .axi_wstrb(axi_08_wstrb),
        .axi_wlast(axi_08_wlast),
        .axi_wvalid(axi_08_wvalid),
        .axi_wready(axi_08_wready),
        .axi_bready(axi_08_bready),
        .axi_bid(axi_08_bid),
        .axi_bresp(axi_08_bresp),
        .axi_bvalid(axi_08_bvalid),
        .axi_rready(axi_08_rready),
        .axi_rid(axi_08_rid),
        .axi_rdata(axi_08_rdata),
        .axi_rresp(axi_08_rresp),
        .axi_rlast(axi_08_rlast),
        .axi_rvalid(axi_08_rvalid)
    );

    // port 9 engine
    wr_engine # (
        .N(N),
        .ADDR_WIDTH(ADDR_WIDTH),
        .HBM_DATA_WIDTH(HBM_DATA_WIDTH),
        .USER_DATA_WIDTH(USER_DATA_WIDTH),
        .CMD_WIDTH(CMD_WIDTH),
        .BURST_SIZE(BURST_SIZE),
        .BURST_LENGTH(BURST_LENGTH),
        .PORT_WIDTH(PORT_WIDTH),
        .STACK_WIDTH(STACK_WIDTH),
        .ENGINE_ID(0),
        .STACK_ID(0),
        .TCQ(TCQ)
    ) wr_eng_09 (
        .clk(clk_09),
        .rst_n(rst_n_09),
        .req(req_09),
        .req_valid(req_valid_09),
        .req_rdy(req_rdy_09),
        .wdata(wdata_09),
        .wdata_valid(wdata_valid_09),
        .rdata(rdata_09),
        .rdata_valid(rdata_valid_09),
        .rdata_rdy(rdata_rdy_09),
        .wresp_valid(wresp_valid_09),
        .wresp_id(wresp_id_09),
        .axi_awaddr(axi_09_awaddr),
        .axi_awvalid(axi_09_awvalid),
        .axi_awready(axi_09_awready),
        .axi_awid(axi_09_awid),
        .axi_awburst(axi_09_awburst),
        .axi_awsize(axi_09_awsize),
        .axi_awlen(axi_09_awlen),
        .axi_araddr(axi_09_araddr),
        .axi_arvalid(axi_09_arvalid),
        .axi_arready(axi_09_arready),
        .axi_arid(axi_09_arid),
        .axi_arburst(axi_09_arburst),
        .axi_arsize(axi_09_arsize),
        .axi_arlen(axi_09_arlen),
        .axi_wdata(axi_09_wdata),
        .axi_wstrb(axi_09_wstrb),
        .axi_wlast(axi_09_wlast),
        .axi_wvalid(axi_09_wvalid),
        .axi_wready(axi_09_wready),
        .axi_bready(axi_09_bready),
        .axi_bid(axi_09_bid),
        .axi_bresp(axi_09_bresp),
        .axi_bvalid(axi_09_bvalid),
        .axi_rready(axi_09_rready),
        .axi_rid(axi_09_rid),
        .axi_rdata(axi_09_rdata),
        .axi_rresp(axi_09_rresp),
        .axi_rlast(axi_09_rlast),
        .axi_rvalid(axi_09_rvalid)
    );

    // port 10 engine
    wr_engine # (
        .N(N),
        .ADDR_WIDTH(ADDR_WIDTH),
        .HBM_DATA_WIDTH(HBM_DATA_WIDTH),
        .USER_DATA_WIDTH(USER_DATA_WIDTH),
        .CMD_WIDTH(CMD_WIDTH),
        .BURST_SIZE(BURST_SIZE),
        .BURST_LENGTH(BURST_LENGTH),
        .PORT_WIDTH(PORT_WIDTH),
        .STACK_WIDTH(STACK_WIDTH),
        .ENGINE_ID(0),
        .STACK_ID(0),
        .TCQ(TCQ)
    ) wr_eng_10 (
        .clk(clk_10),
        .rst_n(rst_n_10),
        .req(req_10),
        .req_valid(req_valid_10),
        .req_rdy(req_rdy_10),
        .wdata(wdata_10),
        .wdata_valid(wdata_valid_10),
        .rdata(rdata_10),
        .rdata_valid(rdata_valid_10),
        .rdata_rdy(rdata_rdy_10),
        .wresp_valid(wresp_valid_10),
        .wresp_id(wresp_id_10),
        .axi_awaddr(axi_10_awaddr),
        .axi_awvalid(axi_10_awvalid),
        .axi_awready(axi_10_awready),
        .axi_awid(axi_10_awid),
        .axi_awburst(axi_10_awburst),
        .axi_awsize(axi_10_awsize),
        .axi_awlen(axi_10_awlen),
        .axi_araddr(axi_10_araddr),
        .axi_arvalid(axi_10_arvalid),
        .axi_arready(axi_10_arready),
        .axi_arid(axi_10_arid),
        .axi_arburst(axi_10_arburst),
        .axi_arsize(axi_10_arsize),
        .axi_arlen(axi_10_arlen),
        .axi_wdata(axi_10_wdata),
        .axi_wstrb(axi_10_wstrb),
        .axi_wlast(axi_10_wlast),
        .axi_wvalid(axi_10_wvalid),
        .axi_wready(axi_10_wready),
        .axi_bready(axi_10_bready),
        .axi_bid(axi_10_bid),
        .axi_bresp(axi_10_bresp),
        .axi_bvalid(axi_10_bvalid),
        .axi_rready(axi_10_rready),
        .axi_rid(axi_10_rid),
        .axi_rdata(axi_10_rdata),
        .axi_rresp(axi_10_rresp),
        .axi_rlast(axi_10_rlast),
        .axi_rvalid(axi_10_rvalid)
    );

    // port 11 engine
    wr_engine # (
        .N(N),
        .ADDR_WIDTH(ADDR_WIDTH),
        .HBM_DATA_WIDTH(HBM_DATA_WIDTH),
        .USER_DATA_WIDTH(USER_DATA_WIDTH),
        .CMD_WIDTH(CMD_WIDTH),
        .BURST_SIZE(BURST_SIZE),
        .BURST_LENGTH(BURST_LENGTH),
        .PORT_WIDTH(PORT_WIDTH),
        .STACK_WIDTH(STACK_WIDTH),
        .ENGINE_ID(0),
        .STACK_ID(0),
        .TCQ(TCQ)
    ) wr_eng_11 (
        .clk(clk_11),
        .rst_n(rst_n_11),
        .req(req_11),
        .req_valid(req_valid_11),
        .req_rdy(req_rdy_11),
        .wdata(wdata_11),
        .wdata_valid(wdata_valid_11),
        .rdata(rdata_11),
        .rdata_valid(rdata_valid_11),
        .rdata_rdy(rdata_rdy_11),
        .wresp_valid(wresp_valid_11),
        .wresp_id(wresp_id_11),
        .axi_awaddr(axi_11_awaddr),
        .axi_awvalid(axi_11_awvalid),
        .axi_awready(axi_11_awready),
        .axi_awid(axi_11_awid),
        .axi_awburst(axi_11_awburst),
        .axi_awsize(axi_11_awsize),
        .axi_awlen(axi_11_awlen),
        .axi_araddr(axi_11_araddr),
        .axi_arvalid(axi_11_arvalid),
        .axi_arready(axi_11_arready),
        .axi_arid(axi_11_arid),
        .axi_arburst(axi_11_arburst),
        .axi_arsize(axi_11_arsize),
        .axi_arlen(axi_11_arlen),
        .axi_wdata(axi_11_wdata),
        .axi_wstrb(axi_11_wstrb),
        .axi_wlast(axi_11_wlast),
        .axi_wvalid(axi_11_wvalid),
        .axi_wready(axi_11_wready),
        .axi_bready(axi_11_bready),
        .axi_bid(axi_11_bid),
        .axi_bresp(axi_11_bresp),
        .axi_bvalid(axi_11_bvalid),
        .axi_rready(axi_11_rready),
        .axi_rid(axi_11_rid),
        .axi_rdata(axi_11_rdata),
        .axi_rresp(axi_11_rresp),
        .axi_rlast(axi_11_rlast),
        .axi_rvalid(axi_11_rvalid)
    );

    // port 12 engine
    wr_engine # (
        .N(N),
        .ADDR_WIDTH(ADDR_WIDTH),
        .HBM_DATA_WIDTH(HBM_DATA_WIDTH),
        .USER_DATA_WIDTH(USER_DATA_WIDTH),
        .CMD_WIDTH(CMD_WIDTH),
        .BURST_SIZE(BURST_SIZE),
        .BURST_LENGTH(BURST_LENGTH),
        .PORT_WIDTH(PORT_WIDTH),
        .STACK_WIDTH(STACK_WIDTH),
        .ENGINE_ID(0),
        .STACK_ID(0),
        .TCQ(TCQ)
    ) wr_eng_12 (
        .clk(clk_12),
        .rst_n(rst_n_12),
        .req(req_12),
        .req_valid(req_valid_12),
        .req_rdy(req_rdy_12),
        .wdata(wdata_12),
        .wdata_valid(wdata_valid_12),
        .rdata(rdata_12),
        .rdata_valid(rdata_valid_12),
        .rdata_rdy(rdata_rdy_12),
        .wresp_valid(wresp_valid_12),
        .wresp_id(wresp_id_12),
        .axi_awaddr(axi_12_awaddr),
        .axi_awvalid(axi_12_awvalid),
        .axi_awready(axi_12_awready),
        .axi_awid(axi_12_awid),
        .axi_awburst(axi_12_awburst),
        .axi_awsize(axi_12_awsize),
        .axi_awlen(axi_12_awlen),
        .axi_araddr(axi_12_araddr),
        .axi_arvalid(axi_12_arvalid),
        .axi_arready(axi_12_arready),
        .axi_arid(axi_12_arid),
        .axi_arburst(axi_12_arburst),
        .axi_arsize(axi_12_arsize),
        .axi_arlen(axi_12_arlen),
        .axi_wdata(axi_12_wdata),
        .axi_wstrb(axi_12_wstrb),
        .axi_wlast(axi_12_wlast),
        .axi_wvalid(axi_12_wvalid),
        .axi_wready(axi_12_wready),
        .axi_bready(axi_12_bready),
        .axi_bid(axi_12_bid),
        .axi_bresp(axi_12_bresp),
        .axi_bvalid(axi_12_bvalid),
        .axi_rready(axi_12_rready),
        .axi_rid(axi_12_rid),
        .axi_rdata(axi_12_rdata),
        .axi_rresp(axi_12_rresp),
        .axi_rlast(axi_12_rlast),
        .axi_rvalid(axi_12_rvalid)
    );

    // port 13 engine
    wr_engine # (
        .N(N),
        .ADDR_WIDTH(ADDR_WIDTH),
        .HBM_DATA_WIDTH(HBM_DATA_WIDTH),
        .USER_DATA_WIDTH(USER_DATA_WIDTH),
        .CMD_WIDTH(CMD_WIDTH),
        .BURST_SIZE(BURST_SIZE),
        .BURST_LENGTH(BURST_LENGTH),
        .PORT_WIDTH(PORT_WIDTH),
        .STACK_WIDTH(STACK_WIDTH),
        .ENGINE_ID(0),
        .STACK_ID(0),
        .TCQ(TCQ)
    ) wr_eng_13 (
        .clk(clk_13),
        .rst_n(rst_n_13),
        .req(req_13),
        .req_valid(req_valid_13),
        .req_rdy(req_rdy_13),
        .wdata(wdata_13),
        .wdata_valid(wdata_valid_13),
        .rdata(rdata_13),
        .rdata_valid(rdata_valid_13),
        .rdata_rdy(rdata_rdy_13),
        .wresp_valid(wresp_valid_13),
        .wresp_id(wresp_id_13),
        .axi_awaddr(axi_13_awaddr),
        .axi_awvalid(axi_13_awvalid),
        .axi_awready(axi_13_awready),
        .axi_awid(axi_13_awid),
        .axi_awburst(axi_13_awburst),
        .axi_awsize(axi_13_awsize),
        .axi_awlen(axi_13_awlen),
        .axi_araddr(axi_13_araddr),
        .axi_arvalid(axi_13_arvalid),
        .axi_arready(axi_13_arready),
        .axi_arid(axi_13_arid),
        .axi_arburst(axi_13_arburst),
        .axi_arsize(axi_13_arsize),
        .axi_arlen(axi_13_arlen),
        .axi_wdata(axi_13_wdata),
        .axi_wstrb(axi_13_wstrb),
        .axi_wlast(axi_13_wlast),
        .axi_wvalid(axi_13_wvalid),
        .axi_wready(axi_13_wready),
        .axi_bready(axi_13_bready),
        .axi_bid(axi_13_bid),
        .axi_bresp(axi_13_bresp),
        .axi_bvalid(axi_13_bvalid),
        .axi_rready(axi_13_rready),
        .axi_rid(axi_13_rid),
        .axi_rdata(axi_13_rdata),
        .axi_rresp(axi_13_rresp),
        .axi_rlast(axi_13_rlast),
        .axi_rvalid(axi_13_rvalid)
    );

    // port 14 engine
    wr_engine # (
        .N(N),
        .ADDR_WIDTH(ADDR_WIDTH),
        .HBM_DATA_WIDTH(HBM_DATA_WIDTH),
        .USER_DATA_WIDTH(USER_DATA_WIDTH),
        .CMD_WIDTH(CMD_WIDTH),
        .BURST_SIZE(BURST_SIZE),
        .BURST_LENGTH(BURST_LENGTH),
        .PORT_WIDTH(PORT_WIDTH),
        .STACK_WIDTH(STACK_WIDTH),
        .ENGINE_ID(0),
        .STACK_ID(0),
        .TCQ(TCQ)
    ) wr_eng_14 (
        .clk(clk_14),
        .rst_n(rst_n_14),
        .req(req_14),
        .req_valid(req_valid_14),
        .req_rdy(req_rdy_14),
        .wdata(wdata_14),
        .wdata_valid(wdata_valid_14),
        .rdata(rdata_14),
        .rdata_valid(rdata_valid_14),
        .rdata_rdy(rdata_rdy_14),
        .wresp_valid(wresp_valid_14),
        .wresp_id(wresp_id_14),
        .axi_awaddr(axi_14_awaddr),
        .axi_awvalid(axi_14_awvalid),
        .axi_awready(axi_14_awready),
        .axi_awid(axi_14_awid),
        .axi_awburst(axi_14_awburst),
        .axi_awsize(axi_14_awsize),
        .axi_awlen(axi_14_awlen),
        .axi_araddr(axi_14_araddr),
        .axi_arvalid(axi_14_arvalid),
        .axi_arready(axi_14_arready),
        .axi_arid(axi_14_arid),
        .axi_arburst(axi_14_arburst),
        .axi_arsize(axi_14_arsize),
        .axi_arlen(axi_14_arlen),
        .axi_wdata(axi_14_wdata),
        .axi_wstrb(axi_14_wstrb),
        .axi_wlast(axi_14_wlast),
        .axi_wvalid(axi_14_wvalid),
        .axi_wready(axi_14_wready),
        .axi_bready(axi_14_bready),
        .axi_bid(axi_14_bid),
        .axi_bresp(axi_14_bresp),
        .axi_bvalid(axi_14_bvalid),
        .axi_rready(axi_14_rready),
        .axi_rid(axi_14_rid),
        .axi_rdata(axi_14_rdata),
        .axi_rresp(axi_14_rresp),
        .axi_rlast(axi_14_rlast),
        .axi_rvalid(axi_14_rvalid)
    );

    // port 15 engine
    wr_engine # (
        .N(N),
        .ADDR_WIDTH(ADDR_WIDTH),
        .HBM_DATA_WIDTH(HBM_DATA_WIDTH),
        .USER_DATA_WIDTH(USER_DATA_WIDTH),
        .CMD_WIDTH(CMD_WIDTH),
        .BURST_SIZE(BURST_SIZE),
        .BURST_LENGTH(BURST_LENGTH),
        .PORT_WIDTH(PORT_WIDTH),
        .STACK_WIDTH(STACK_WIDTH),
        .ENGINE_ID(0),
        .STACK_ID(0),
        .TCQ(TCQ)
    ) wr_eng_15 (
        .clk(clk_15),
        .rst_n(rst_n_15),
        .req(req_15),
        .req_valid(req_valid_15),
        .req_rdy(req_rdy_15),
        .wdata(wdata_15),
        .wdata_valid(wdata_valid_15),
        .rdata(rdata_15),
        .rdata_valid(rdata_valid_15),
        .rdata_rdy(rdata_rdy_15),
        .wresp_valid(wresp_valid_15),
        .wresp_id(wresp_id_15),
        .axi_awaddr(axi_15_awaddr),
        .axi_awvalid(axi_15_awvalid),
        .axi_awready(axi_15_awready),
        .axi_awid(axi_15_awid),
        .axi_awburst(axi_15_awburst),
        .axi_awsize(axi_15_awsize),
        .axi_awlen(axi_15_awlen),
        .axi_araddr(axi_15_araddr),
        .axi_arvalid(axi_15_arvalid),
        .axi_arready(axi_15_arready),
        .axi_arid(axi_15_arid),
        .axi_arburst(axi_15_arburst),
        .axi_arsize(axi_15_arsize),
        .axi_arlen(axi_15_arlen),
        .axi_wdata(axi_15_wdata),
        .axi_wstrb(axi_15_wstrb),
        .axi_wlast(axi_15_wlast),
        .axi_wvalid(axi_15_wvalid),
        .axi_wready(axi_15_wready),
        .axi_bready(axi_15_bready),
        .axi_bid(axi_15_bid),
        .axi_bresp(axi_15_bresp),
        .axi_bvalid(axi_15_bvalid),
        .axi_rready(axi_15_rready),
        .axi_rid(axi_15_rid),
        .axi_rdata(axi_15_rdata),
        .axi_rresp(axi_15_rresp),
        .axi_rlast(axi_15_rlast),
        .axi_rvalid(axi_15_rvalid)
    );

    hbm_0 hbm (
        .HBM_REF_CLK_0(HBM_REF_CLK_0),
        // port 0 signals
        .AXI_00_ACLK(clk_00),
        .AXI_00_ARESET_N(rst_n_00),
        .AXI_00_ARADDR(axi_00_araddr),
        .AXI_00_ARBURST(axi_00_arburst),
        .AXI_00_ARID(axi_00_arid),
        .AXI_00_ARLEN(axi_00_arlen),
        .AXI_00_ARREADY(axi_00_arready),
        .AXI_00_ARSIZE(axi_00_arsize),
        .AXI_00_ARVALID(axi_00_arvalid),
        .AXI_00_AWADDR(axi_00_awaddr),
        .AXI_00_AWBURST(axi_00_awburst),
        .AXI_00_AWID(axi_00_awid),
        .AXI_00_AWLEN(axi_00_awlen),
        .AXI_00_AWREADY(axi_00_awready),
        .AXI_00_AWSIZE(axi_00_awsize),
        .AXI_00_AWVALID(axi_00_awvalid),
        .AXI_00_BID(axi_00_bid),
        .AXI_00_BREADY(axi_00_bready),
        .AXI_00_BRESP(axi_00_bresp),
        .AXI_00_BVALID(axi_00_bvalid),
        .AXI_00_RDATA(axi_00_rdata),
        .AXI_00_RID(axi_00_rid),
        .AXI_00_RLAST(axi_00_rlast),
        .AXI_00_RREADY(axi_00_rready),
        .AXI_00_RRESPP(axi_00_rresp),
        .AXI_00_RVALID(axi_00_rvalid),
        .AXI_00_WDATA(axi_00_wdata),
        .AXI_00_WLAST(axi_00_wlast),
        .AXI_00_WREADY(axi_00_wready),
        .AXI_00_WSTRB(axi_00_wstrb),
        .AXI_00_WVALID(axi_00_wvalid),
        // port 1 signals
        .AXI_01_ACLK(clk_01),
        .AXI_01_ARESET_N(rst_n_01),
        .AXI_01_ARADDR(axi_01_araddr),
        .AXI_01_ARBURST(axi_01_arburst),
        .AXI_01_ARID(axi_01_arid),
        .AXI_01_ARLEN(axi_01_arlen),
        .AXI_01_ARREADY(axi_01_arready),
        .AXI_01_ARSIZE(axi_01_arsize),
        .AXI_01_ARVALID(axi_01_arvalid),
        .AXI_01_AWADDR(axi_01_awaddr),
        .AXI_01_AWBURST(axi_01_awburst),
        .AXI_01_AWID(axi_01_awid),
        .AXI_01_AWLEN(axi_01_awlen),
        .AXI_01_AWREADY(axi_01_awready),
        .AXI_01_AWSIZE(axi_01_awsize),
        .AXI_01_AWVALID(axi_01_awvalid),
        .AXI_01_BID(axi_01_bid),
        .AXI_01_BREADY(axi_01_bready),
        .AXI_01_BRESP(axi_01_bresp),
        .AXI_01_BVALID(axi_01_bvalid),
        .AXI_01_RDATA(axi_01_rdata),
        .AXI_01_RID(axi_01_rid),
        .AXI_01_RLAST(axi_01_rlast),
        .AXI_01_RREADY(axi_01_rready),
        .AXI_01_RRESPP(axi_01_rresp),
        .AXI_01_RVALID(axi_01_rvalid),
        .AXI_01_WDATA(axi_01_wdata),
        .AXI_01_WLAST(axi_01_wlast),
        .AXI_01_WREADY(axi_01_wready),
        .AXI_01_WSTRB(axi_01_wstrb),
        .AXI_01_WVALID(axi_01_wvalid),
        // port 2 signals
        .AXI_02_ACLK(clk_02),
        .AXI_02_ARESET_N(rst_n_02),
        .AXI_02_ARADDR(axi_02_araddr),
        .AXI_02_ARBURST(axi_02_arburst),
        .AXI_02_ARID(axi_02_arid),
        .AXI_02_ARLEN(axi_02_arlen),
        .AXI_02_ARREADY(axi_02_arready),
        .AXI_02_ARSIZE(axi_02_arsize),
        .AXI_02_ARVALID(axi_02_arvalid),
        .AXI_02_AWADDR(axi_02_awaddr),
        .AXI_02_AWBURST(axi_02_awburst),
        .AXI_02_AWID(axi_02_awid),
        .AXI_02_AWLEN(axi_02_awlen),
        .AXI_02_AWREADY(axi_02_awready),
        .AXI_02_AWSIZE(axi_02_awsize),
        .AXI_02_AWVALID(axi_02_awvalid),
        .AXI_02_BID(axi_02_bid),
        .AXI_02_BREADY(axi_02_bready),
        .AXI_02_BRESP(axi_02_bresp),
        .AXI_02_BVALID(axi_02_bvalid),
        .AXI_02_RDATA(axi_02_rdata),
        .AXI_02_RID(axi_02_rid),
        .AXI_02_RLAST(axi_02_rlast),
        .AXI_02_RREADY(axi_02_rready),
        .AXI_02_RRESPP(axi_02_rresp),
        .AXI_02_RVALID(axi_02_rvalid),
        .AXI_02_WDATA(axi_02_wdata),
        .AXI_02_WLAST(axi_02_wlast),
        .AXI_02_WREADY(axi_02_wready),
        .AXI_02_WSTRB(axi_02_wstrb),
        .AXI_02_WVALID(axi_02_wvalid),
        // port 3 signals
        .AXI_03_ACLK(clk_03),
        .AXI_03_ARESET_N(rst_n_03),
        .AXI_03_ARADDR(axi_03_araddr),
        .AXI_03_ARBURST(axi_03_arburst),
        .AXI_03_ARID(axi_03_arid),
        .AXI_03_ARLEN(axi_03_arlen),
        .AXI_03_ARREADY(axi_03_arready),
        .AXI_03_ARSIZE(axi_03_arsize),
        .AXI_03_ARVALID(axi_03_arvalid),
        .AXI_03_AWADDR(axi_03_awaddr),
        .AXI_03_AWBURST(axi_03_awburst),
        .AXI_03_AWID(axi_03_awid),
        .AXI_03_AWLEN(axi_03_awlen),
        .AXI_03_AWREADY(axi_03_awready),
        .AXI_03_AWSIZE(axi_03_awsize),
        .AXI_03_AWVALID(axi_03_awvalid),
        .AXI_03_BID(axi_03_bid),
        .AXI_03_BREADY(axi_03_bready),
        .AXI_03_BRESP(axi_03_bresp),
        .AXI_03_BVALID(axi_03_bvalid),
        .AXI_03_RDATA(axi_03_rdata),
        .AXI_03_RID(axi_03_rid),
        .AXI_03_RLAST(axi_03_rlast),
        .AXI_03_RREADY(axi_03_rready),
        .AXI_03_RRESPP(axi_03_rresp),
        .AXI_03_RVALID(axi_03_rvalid),
        .AXI_03_WDATA(axi_03_wdata),
        .AXI_03_WLAST(axi_03_wlast),
        .AXI_03_WREADY(axi_03_wready),
        .AXI_03_WSTRB(axi_03_wstrb),
        .AXI_03_WVALID(axi_03_wvalid),
        // port 4 signals
        .AXI_04_ACLK(clk_04),
        .AXI_04_ARESET_N(rst_n_04),
        .AXI_04_ARADDR(axi_04_araddr),
        .AXI_04_ARBURST(axi_04_arburst),
        .AXI_04_ARID(axi_04_arid),
        .AXI_04_ARLEN(axi_04_arlen),
        .AXI_04_ARREADY(axi_04_arready),
        .AXI_04_ARSIZE(axi_04_arsize),
        .AXI_04_ARVALID(axi_04_arvalid),
        .AXI_04_AWADDR(axi_04_awaddr),
        .AXI_04_AWBURST(axi_04_awburst),
        .AXI_04_AWID(axi_04_awid),
        .AXI_04_AWLEN(axi_04_awlen),
        .AXI_04_AWREADY(axi_04_awready),
        .AXI_04_AWSIZE(axi_04_awsize),
        .AXI_04_AWVALID(axi_04_awvalid),
        .AXI_04_BID(axi_04_bid),
        .AXI_04_BREADY(axi_04_bready),
        .AXI_04_BRESP(axi_04_bresp),
        .AXI_04_BVALID(axi_04_bvalid),
        .AXI_04_RDATA(axi_04_rdata),
        .AXI_04_RID(axi_04_rid),
        .AXI_04_RLAST(axi_04_rlast),
        .AXI_04_RREADY(axi_04_rready),
        .AXI_04_RRESPP(axi_04_rresp),
        .AXI_04_RVALID(axi_04_rvalid),
        .AXI_04_WDATA(axi_04_wdata),
        .AXI_04_WLAST(axi_04_wlast),
        .AXI_04_WREADY(axi_04_wready),
        .AXI_04_WSTRB(axi_04_wstrb),
        .AXI_04_WVALID(axi_04_wvalid),
        // port 5 signals
        .AXI_05_ACLK(clk_05),
        .AXI_05_ARESET_N(rst_n_05),
        .AXI_05_ARADDR(axi_05_araddr),
        .AXI_05_ARBURST(axi_05_arburst),
        .AXI_05_ARID(axi_05_arid),
        .AXI_05_ARLEN(axi_05_arlen),
        .AXI_05_ARREADY(axi_05_arready),
        .AXI_05_ARSIZE(axi_05_arsize),
        .AXI_05_ARVALID(axi_05_arvalid),
        .AXI_05_AWADDR(axi_05_awaddr),
        .AXI_05_AWBURST(axi_05_awburst),
        .AXI_05_AWID(axi_05_awid),
        .AXI_05_AWLEN(axi_05_awlen),
        .AXI_05_AWREADY(axi_05_awready),
        .AXI_05_AWSIZE(axi_05_awsize),
        .AXI_05_AWVALID(axi_05_awvalid),
        .AXI_05_BID(axi_05_bid),
        .AXI_05_BREADY(axi_05_bready),
        .AXI_05_BRESP(axi_05_bresp),
        .AXI_05_BVALID(axi_05_bvalid),
        .AXI_05_RDATA(axi_05_rdata),
        .AXI_05_RID(axi_05_rid),
        .AXI_05_RLAST(axi_05_rlast),
        .AXI_05_RREADY(axi_05_rready),
        .AXI_05_RRESPP(axi_05_rresp),
        .AXI_05_RVALID(axi_05_rvalid),
        .AXI_05_WDATA(axi_05_wdata),
        .AXI_05_WLAST(axi_05_wlast),
        .AXI_05_WREADY(axi_05_wready),
        .AXI_05_WSTRB(axi_05_wstrb),
        .AXI_05_WVALID(axi_05_wvalid),
        // port 6 signals
        .AXI_06_ACLK(clk_06),
        .AXI_06_ARESET_N(rst_n_06),
        .AXI_06_ARADDR(axi_06_araddr),
        .AXI_06_ARBURST(axi_06_arburst),
        .AXI_06_ARID(axi_06_arid),
        .AXI_06_ARLEN(axi_06_arlen),
        .AXI_06_ARREADY(axi_06_arready),
        .AXI_06_ARSIZE(axi_06_arsize),
        .AXI_06_ARVALID(axi_06_arvalid),
        .AXI_06_AWADDR(axi_06_awaddr),
        .AXI_06_AWBURST(axi_06_awburst),
        .AXI_06_AWID(axi_06_awid),
        .AXI_06_AWLEN(axi_06_awlen),
        .AXI_06_AWREADY(axi_06_awready),
        .AXI_06_AWSIZE(axi_06_awsize),
        .AXI_06_AWVALID(axi_06_awvalid),
        .AXI_06_BID(axi_06_bid),
        .AXI_06_BREADY(axi_06_bready),
        .AXI_06_BRESP(axi_06_bresp),
        .AXI_06_BVALID(axi_06_bvalid),
        .AXI_06_RDATA(axi_06_rdata),
        .AXI_06_RID(axi_06_rid),
        .AXI_06_RLAST(axi_06_rlast),
        .AXI_06_RREADY(axi_06_rready),
        .AXI_06_RRESPP(axi_06_rresp),
        .AXI_06_RVALID(axi_06_rvalid),
        .AXI_06_WDATA(axi_06_wdata),
        .AXI_06_WLAST(axi_06_wlast),
        .AXI_06_WREADY(axi_06_wready),
        .AXI_06_WSTRB(axi_06_wstrb),
        .AXI_06_WVALID(axi_06_wvalid),
        // port 7 signals
        .AXI_07_ACLK(clk_07),
        .AXI_07_ARESET_N(rst_n_07),
        .AXI_07_ARADDR(axi_07_araddr),
        .AXI_07_ARBURST(axi_07_arburst),
        .AXI_07_ARID(axi_07_arid),
        .AXI_07_ARLEN(axi_07_arlen),
        .AXI_07_ARREADY(axi_07_arready),
        .AXI_07_ARSIZE(axi_07_arsize),
        .AXI_07_ARVALID(axi_07_arvalid),
        .AXI_07_AWADDR(axi_07_awaddr),
        .AXI_07_AWBURST(axi_07_awburst),
        .AXI_07_AWID(axi_07_awid),
        .AXI_07_AWLEN(axi_07_awlen),
        .AXI_07_AWREADY(axi_07_awready),
        .AXI_07_AWSIZE(axi_07_awsize),
        .AXI_07_AWVALID(axi_07_awvalid),
        .AXI_07_BID(axi_07_bid),
        .AXI_07_BREADY(axi_07_bready),
        .AXI_07_BRESP(axi_07_bresp),
        .AXI_07_BVALID(axi_07_bvalid),
        .AXI_07_RDATA(axi_07_rdata),
        .AXI_07_RID(axi_07_rid),
        .AXI_07_RLAST(axi_07_rlast),
        .AXI_07_RREADY(axi_07_rready),
        .AXI_07_RRESPP(axi_07_rresp),
        .AXI_07_RVALID(axi_07_rvalid),
        .AXI_07_WDATA(axi_07_wdata),
        .AXI_07_WLAST(axi_07_wlast),
        .AXI_07_WREADY(axi_07_wready),
        .AXI_07_WSTRB(axi_07_wstrb),
        .AXI_07_WVALID(axi_07_wvalid),
        // port 0 signals
        .AXI_08_ACLK(clk_08),
        .AXI_08_ARESET_N(rst_n_08),
        .AXI_08_ARADDR(axi_08_araddr),
        .AXI_08_ARBURST(axi_08_arburst),
        .AXI_08_ARID(axi_08_arid),
        .AXI_08_ARLEN(axi_08_arlen),
        .AXI_08_ARREADY(axi_08_arready),
        .AXI_08_ARSIZE(axi_08_arsize),
        .AXI_08_ARVALID(axi_08_arvalid),
        .AXI_08_AWADDR(axi_08_awaddr),
        .AXI_08_AWBURST(axi_08_awburst),
        .AXI_08_AWID(axi_08_awid),
        .AXI_08_AWLEN(axi_08_awlen),
        .AXI_08_AWREADY(axi_08_awready),
        .AXI_08_AWSIZE(axi_08_awsize),
        .AXI_08_AWVALID(axi_08_awvalid),
        .AXI_08_BID(axi_08_bid),
        .AXI_08_BREADY(axi_08_bready),
        .AXI_08_BRESP(axi_08_bresp),
        .AXI_08_BVALID(axi_08_bvalid),
        .AXI_08_RDATA(axi_08_rdata),
        .AXI_08_RID(axi_08_rid),
        .AXI_08_RLAST(axi_08_rlast),
        .AXI_08_RREADY(axi_08_rready),
        .AXI_08_RRESPP(axi_08_rresp),
        .AXI_08_RVALID(axi_08_rvalid),
        .AXI_08_WDATA(axi_08_wdata),
        .AXI_08_WLAST(axi_08_wlast),
        .AXI_08_WREADY(axi_08_wready),
        .AXI_08_WSTRB(axi_08_wstrb),
        .AXI_08_WVALID(axi_08_wvalid),
        // port 9 signals
        .AXI_09_ACLK(clk_09),
        .AXI_09_ARESET_N(rst_n_09),
        .AXI_09_ARADDR(axi_09_araddr),
        .AXI_09_ARBURST(axi_09_arburst),
        .AXI_09_ARID(axi_09_arid),
        .AXI_09_ARLEN(axi_09_arlen),
        .AXI_09_ARREADY(axi_09_arready),
        .AXI_09_ARSIZE(axi_09_arsize),
        .AXI_09_ARVALID(axi_09_arvalid),
        .AXI_09_AWADDR(axi_09_awaddr),
        .AXI_09_AWBURST(axi_09_awburst),
        .AXI_09_AWID(axi_09_awid),
        .AXI_09_AWLEN(axi_09_awlen),
        .AXI_09_AWREADY(axi_09_awready),
        .AXI_09_AWSIZE(axi_09_awsize),
        .AXI_09_AWVALID(axi_09_awvalid),
        .AXI_09_BID(axi_09_bid),
        .AXI_09_BREADY(axi_09_bready),
        .AXI_09_BRESP(axi_09_bresp),
        .AXI_09_BVALID(axi_09_bvalid),
        .AXI_09_RDATA(axi_09_rdata),
        .AXI_09_RID(axi_09_rid),
        .AXI_09_RLAST(axi_09_rlast),
        .AXI_09_RREADY(axi_09_rready),
        .AXI_09_RRESPP(axi_09_rresp),
        .AXI_09_RVALID(axi_09_rvalid),
        .AXI_09_WDATA(axi_09_wdata),
        .AXI_09_WLAST(axi_09_wlast),
        .AXI_09_WREADY(axi_09_wready),
        .AXI_09_WSTRB(axi_09_wstrb),
        .AXI_09_WVALID(axi_09_wvalid),
        // port 10 signals
        .AXI_10_ACLK(clk_10),
        .AXI_10_ARESET_N(rst_n_10),
        .AXI_10_ARADDR(axi_10_araddr),
        .AXI_10_ARBURST(axi_10_arburst),
        .AXI_10_ARID(axi_10_arid),
        .AXI_10_ARLEN(axi_10_arlen),
        .AXI_10_ARREADY(axi_10_arready),
        .AXI_10_ARSIZE(axi_10_arsize),
        .AXI_10_ARVALID(axi_10_arvalid),
        .AXI_10_AWADDR(axi_10_awaddr),
        .AXI_10_AWBURST(axi_10_awburst),
        .AXI_10_AWID(axi_10_awid),
        .AXI_10_AWLEN(axi_10_awlen),
        .AXI_10_AWREADY(axi_10_awready),
        .AXI_10_AWSIZE(axi_10_awsize),
        .AXI_10_AWVALID(axi_10_awvalid),
        .AXI_10_BID(axi_10_bid),
        .AXI_10_BREADY(axi_10_bready),
        .AXI_10_BRESP(axi_10_bresp),
        .AXI_10_BVALID(axi_10_bvalid),
        .AXI_10_RDATA(axi_10_rdata),
        .AXI_10_RID(axi_10_rid),
        .AXI_10_RLAST(axi_10_rlast),
        .AXI_10_RREADY(axi_10_rready),
        .AXI_10_RRESPP(axi_10_rresp),
        .AXI_10_RVALID(axi_10_rvalid),
        .AXI_10_WDATA(axi_10_wdata),
        .AXI_10_WLAST(axi_10_wlast),
        .AXI_10_WREADY(axi_10_wready),
        .AXI_10_WSTRB(axi_10_wstrb),
        .AXI_10_WVALID(axi_10_wvalid),
        // port 11 signals
        .AXI_11_ACLK(clk_11),
        .AXI_11_ARESET_N(rst_n_11),
        .AXI_11_ARADDR(axi_11_araddr),
        .AXI_11_ARBURST(axi_11_arburst),
        .AXI_11_ARID(axi_11_arid),
        .AXI_11_ARLEN(axi_11_arlen),
        .AXI_11_ARREADY(axi_11_arready),
        .AXI_11_ARSIZE(axi_11_arsize),
        .AXI_11_ARVALID(axi_11_arvalid),
        .AXI_11_AWADDR(axi_11_awaddr),
        .AXI_11_AWBURST(axi_11_awburst),
        .AXI_11_AWID(axi_11_awid),
        .AXI_11_AWLEN(axi_11_awlen),
        .AXI_11_AWREADY(axi_11_awready),
        .AXI_11_AWSIZE(axi_11_awsize),
        .AXI_11_AWVALID(axi_11_awvalid),
        .AXI_11_BID(axi_11_bid),
        .AXI_11_BREADY(axi_11_bready),
        .AXI_11_BRESP(axi_11_bresp),
        .AXI_11_BVALID(axi_11_bvalid),
        .AXI_11_RDATA(axi_11_rdata),
        .AXI_11_RID(axi_11_rid),
        .AXI_11_RLAST(axi_11_rlast),
        .AXI_11_RREADY(axi_11_rready),
        .AXI_11_RRESPP(axi_11_rresp),
        .AXI_11_RVALID(axi_11_rvalid),
        .AXI_11_WDATA(axi_11_wdata),
        .AXI_11_WLAST(axi_11_wlast),
        .AXI_11_WREADY(axi_11_wready),
        .AXI_11_WSTRB(axi_11_wstrb),
        .AXI_11_WVALID(axi_11_wvalid),
        // port 12 signals
        .AXI_12_ACLK(clk_12),
        .AXI_12_ARESET_N(rst_n_12),
        .AXI_12_ARADDR(axi_12_araddr),
        .AXI_12_ARBURST(axi_12_arburst),
        .AXI_12_ARID(axi_12_arid),
        .AXI_12_ARLEN(axi_12_arlen),
        .AXI_12_ARREADY(axi_12_arready),
        .AXI_12_ARSIZE(axi_12_arsize),
        .AXI_12_ARVALID(axi_12_arvalid),
        .AXI_12_AWADDR(axi_12_awaddr),
        .AXI_12_AWBURST(axi_12_awburst),
        .AXI_12_AWID(axi_12_awid),
        .AXI_12_AWLEN(axi_12_awlen),
        .AXI_12_AWREADY(axi_12_awready),
        .AXI_12_AWSIZE(axi_12_awsize),
        .AXI_12_AWVALID(axi_12_awvalid),
        .AXI_12_BID(axi_12_bid),
        .AXI_12_BREADY(axi_12_bready),
        .AXI_12_BRESP(axi_12_bresp),
        .AXI_12_BVALID(axi_12_bvalid),
        .AXI_12_RDATA(axi_12_rdata),
        .AXI_12_RID(axi_12_rid),
        .AXI_12_RLAST(axi_12_rlast),
        .AXI_12_RREADY(axi_12_rready),
        .AXI_12_RRESPP(axi_12_rresp),
        .AXI_12_RVALID(axi_12_rvalid),
        .AXI_12_WDATA(axi_12_wdata),
        .AXI_12_WLAST(axi_12_wlast),
        .AXI_12_WREADY(axi_12_wready),
        .AXI_12_WSTRB(axi_12_wstrb),
        .AXI_12_WVALID(axi_12_wvalid),
        // port 13 signals
        .AXI_13_ACLK(clk_13),
        .AXI_13_ARESET_N(rst_n_13),
        .AXI_13_ARADDR(axi_13_araddr),
        .AXI_13_ARBURST(axi_13_arburst),
        .AXI_13_ARID(axi_13_arid),
        .AXI_13_ARLEN(axi_13_arlen),
        .AXI_13_ARREADY(axi_13_arready),
        .AXI_13_ARSIZE(axi_13_arsize),
        .AXI_13_ARVALID(axi_13_arvalid),
        .AXI_13_AWADDR(axi_13_awaddr),
        .AXI_13_AWBURST(axi_13_awburst),
        .AXI_13_AWID(axi_13_awid),
        .AXI_13_AWLEN(axi_13_awlen),
        .AXI_13_AWREADY(axi_13_awready),
        .AXI_13_AWSIZE(axi_13_awsize),
        .AXI_13_AWVALID(axi_13_awvalid),
        .AXI_13_BID(axi_13_bid),
        .AXI_13_BREADY(axi_13_bready),
        .AXI_13_BRESP(axi_13_bresp),
        .AXI_13_BVALID(axi_13_bvalid),
        .AXI_13_RDATA(axi_13_rdata),
        .AXI_13_RID(axi_13_rid),
        .AXI_13_RLAST(axi_13_rlast),
        .AXI_13_RREADY(axi_13_rready),
        .AXI_13_RRESPP(axi_13_rresp),
        .AXI_13_RVALID(axi_13_rvalid),
        .AXI_13_WDATA(axi_13_wdata),
        .AXI_13_WLAST(axi_13_wlast),
        .AXI_13_WREADY(axi_13_wready),
        .AXI_13_WSTRB(axi_13_wstrb),
        .AXI_13_WVALID(axi_13_wvalid),
        // port 14 signals
        .AXI_14_ACLK(clk_14),
        .AXI_14_ARESET_N(rst_n_14),
        .AXI_14_ARADDR(axi_14_araddr),
        .AXI_14_ARBURST(axi_14_arburst),
        .AXI_14_ARID(axi_14_arid),
        .AXI_14_ARLEN(axi_14_arlen),
        .AXI_14_ARREADY(axi_14_arready),
        .AXI_14_ARSIZE(axi_14_arsize),
        .AXI_14_ARVALID(axi_14_arvalid),
        .AXI_14_AWADDR(axi_14_awaddr),
        .AXI_14_AWBURST(axi_14_awburst),
        .AXI_14_AWID(axi_14_awid),
        .AXI_14_AWLEN(axi_14_awlen),
        .AXI_14_AWREADY(axi_14_awready),
        .AXI_14_AWSIZE(axi_14_awsize),
        .AXI_14_AWVALID(axi_14_awvalid),
        .AXI_14_BID(axi_14_bid),
        .AXI_14_BREADY(axi_14_bready),
        .AXI_14_BRESP(axi_14_bresp),
        .AXI_14_BVALID(axi_14_bvalid),
        .AXI_14_RDATA(axi_14_rdata),
        .AXI_14_RID(axi_14_rid),
        .AXI_14_RLAST(axi_14_rlast),
        .AXI_14_RREADY(axi_14_rready),
        .AXI_14_RRESPP(axi_14_rresp),
        .AXI_14_RVALID(axi_14_rvalid),
        .AXI_14_WDATA(axi_14_wdata),
        .AXI_14_WLAST(axi_14_wlast),
        .AXI_14_WREADY(axi_14_wready),
        .AXI_14_WSTRB(axi_14_wstrb),
        .AXI_14_WVALID(axi_14_wvalid),
        // port 15 signals
        .AXI_15_ACLK(clk_15),
        .AXI_15_ARESET_N(rst_n_15),
        .AXI_15_ARADDR(axi_15_araddr),
        .AXI_15_ARBURST(axi_15_arburst),
        .AXI_15_ARID(axi_15_arid),
        .AXI_15_ARLEN(axi_15_arlen),
        .AXI_15_ARREADY(axi_15_arready),
        .AXI_15_ARSIZE(axi_15_arsize),
        .AXI_15_ARVALID(axi_15_arvalid),
        .AXI_15_AWADDR(axi_15_awaddr),
        .AXI_15_AWBURST(axi_15_awburst),
        .AXI_15_AWID(axi_15_awid),
        .AXI_15_AWLEN(axi_15_awlen),
        .AXI_15_AWREADY(axi_15_awready),
        .AXI_15_AWSIZE(axi_15_awsize),
        .AXI_15_AWVALID(axi_15_awvalid),
        .AXI_15_BID(axi_15_bid),
        .AXI_15_BREADY(axi_15_bready),
        .AXI_15_BRESP(axi_15_bresp),
        .AXI_15_BVALID(axi_15_bvalid),
        .AXI_15_RDATA(axi_15_rdata),
        .AXI_15_RID(axi_15_rid),
        .AXI_15_RLAST(axi_15_rlast),
        .AXI_15_RREADY(axi_15_rready),
        .AXI_15_RRESPP(axi_15_rresp),
        .AXI_15_RVALID(axi_15_rvalid),
        .AXI_15_WDATA(axi_15_wdata),
        .AXI_15_WLAST(axi_15_wlast),
        .AXI_15_WREADY(axi_15_wready),
        .AXI_15_WSTRB(axi_15_wstrb),
        .AXI_15_WVALID(axi_15_wvalid)
    );

endmodule
