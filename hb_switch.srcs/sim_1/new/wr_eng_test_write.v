`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 04/11/2025 04:51:15 PM
// Design Name: 
// Module Name: wr_eng_test_write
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


module wr_eng_test_write();
    localparam ADDR_WIDTH = 28;
    localparam DATA_WIDTH = 256;
    localparam CMD_WIDTH = 1;
    localparam BURST_WIDTH = 4;
    localparam STACK_WIDTH = 1;
    localparam PORT_WIDTH = 4;
    localparam AXI_ADDR_WIDTH = ADDR_WIDTH + PORT_WIDTH + STACK_WIDTH;
    localparam TCQ = 1;
    
    localparam READ = 0;
    localparam WRITE = 1;

    reg clk;
    reg rst_n;
    
    reg [ADDR_WIDTH-1:0] addr;
    reg cmd;
    reg [3:0] burst_len;

    reg [DATA_WIDTH-1:0] wdata;
    reg [DATA_WIDTH/8-1:0] wstrb;
    reg wlast;

    wire [DATA_WIDTH-1:0] rdata;
    wire rlast;
    wire rvalid;

    wire bvalid;
    wire bid;

    wire req_rdy;
    wire wdata_rdy;
    reg req_en;
    reg wdata_en;

    wire [ADDR_WIDTH-1:0] axi_awaddr;
    wire axi_awvalid;
    wire [5:0] axi_awid;
    reg axi_awready;
    wire [1:0] axi_awburst;
    wire [2:0] axi_awsize;
    wire [3:0] axi_awlen;

    wire [ADDR_WIDTH-1:0] axi_araddr;
    wire axi_arvalid;
    wire [5:0] axi_arid;
    reg axi_arready;
    wire [1:0] axi_arburst;
    wire [2:0] axi_arsize;
    wire [3:0] axi_arlen;

    wire [DATA_WIDTH-1:0] axi_wdata;
    wire [DATA_WIDTH/8-1:0] axi_wstrb;
    wire axi_wlast;
    wire axi_wvalid;
    reg axi_wready;

    wire axi_bready;
    reg axi_bvalid;
    reg [1:0] axi_bresp;
    reg [5:0] axi_bid;

    wire axi_rready;
    reg [5:0] axi_rid;
    reg [DATA_WIDTH-1:0] axi_rdata;
    reg [1:0] axi_rresp;
    reg axi_rlast;
    reg axi_rvalid;

    wr_engine # (
        .ADDR_WIDTH(ADDR_WIDTH),
        .DATA_WIDTH(DATA_WIDTH),
        .CMD_WIDTH(CMD_WIDTH),
        .BURST_WIDTH(BURST_WIDTH),
        .PORT_WIDTH(PORT_WIDTH),
        .STACK_WIDTH(STACK_WIDTH),
        .TCQ(TCQ)
    ) uut (
        .i_clk(clk),
        .i_rst_n(rst_n),
        .i_addr(addr),
        .i_cmd(cmd),
        .i_burst_len(burst_len),
        .i_wdata(wdata),
        .i_wmask(wstrb),
        .i_wlast(wlast),
        .o_rdata(rdata),
        .o_rlast(rlast),
        .o_rvalid(rvalid),
        .o_bvalid(bvalid),
        .o_bid(bid),
        .i_req_wr_en(req_en),
        .i_data_wr_en(wdata_en),
        .o_req_fifo_ready(req_rdy),
        .o_data_fifo_ready(wdata_rdy),
        .o_axi_AWADDR(axi_awaddr),
        .o_axi_AWBURST(axi_awburst),
        .o_axi_AWID(axi_awid),
        .o_axi_AWLEN(axi_awlen),
        .o_axi_AWSIZE(axi_awsize),
        .o_axi_AWVALID(axi_awvalid),
        .i_axi_AWREADY(axi_awready),
        .o_axi_ARADDR(axi_araddr),
        .o_axi_ARBURST(axi_arburst),
        .o_axi_ARID(axi_arid),
        .o_axi_ARLEN(axi_arlen),
        .o_axi_ARSIZE(axi_arsize),
        .o_axi_ARVALID(axi_arvalid),
        .i_axi_ARREADY(axi_arready),
        .o_axi_WDATA(axi_wdata),
        .o_axi_WVALID(axi_wvalid),
        .o_axi_WSTRB(axi_wstrb),
        .o_axi_WLAST(axi_wlast),
        .i_axi_WREADY(axi_wready),
        .o_axi_RREADY(axi_rready),
        .i_axi_RDATA(axi_rdata),
        .i_axi_RVALID(axi_rvalid),
        .i_axi_RLAST(axi_rlast),
        .i_axi_RRESP(axi_rresp),
        .i_axi_RID(axi_rid),
        .o_axi_BREADY(axi_bready),
        .i_axi_BVALID(axi_bvalid),
        .i_axi_BID(axi_bid),
        .i_axi_BRESP(axi_bresp)
    );

    always begin
        clk = 1'b1;
        #5;
        clk = 1'b0;
        #5;
    end

    initial begin
        rst_n = 0;
        
        axi_awready = 0;
        axi_arready = 0;
        axi_wready = 0;
        
        req_en = 0;
        wdata_en = 0;

        addr = 0;
        cmd = WRITE;
        burst_len = 1;

        wdata = 0;
        wstrb = 0;
        wlast = 0;

        #11;
        rst_n = 1;
        axi_wready = 1;
        axi_awready = 1;
        axi_arready = 1;

        #10;
        req_en = 1;
        wdata_en = 1;
        wdata = {(DATA_WIDTH/2){2'b01}};
        wstrb = {(DATA_WIDTH/8){1'b1}};
        wlast = 0;

        #10;
        req_en = 0;
        wdata_en = 1;
        wdata = wdata + 1;
        wstrb = {(DATA_WIDTH/8){1'b1}};
        wlast = 1;
        
        #10
        req_en = 1;
        addr = addr + 64;
        wdata_en = 1;
        wdata = wdata + 1;
        wstrb = {(DATA_WIDTH/8){1'b1}};
        wlast = 0;

        #10
        req_en = 0;
        wdata_en = 1;
        wdata = wdata + 1;
        wstrb = {(DATA_WIDTH/8){1'b1}};
        wlast = 1;

        #10
        req_en = 1;
        addr = addr + 64;
        wdata_en = 1;
        wdata = wdata + 1;
        wstrb = {(DATA_WIDTH/8){1'b1}};
        wlast = 0;
        
        #10
        req_en = 0;
        wdata_en = 1;
        wdata = wdata + 1;
        wstrb = {(DATA_WIDTH/8){1'b1}};
        wlast = 1;

        #10
        wdata_en = 1;
        wdata = wdata + 1;
        wstrb = {(DATA_WIDTH/8){1'b1}};
        wlast = 0;
        axi_wready = 0;

        #10
        axi_wready = 1;
        
        

    end

endmodule
