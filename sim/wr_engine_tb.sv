`timescale 1ns / 1ps

module wr_engine_tb(

    );

    parameter N = 4;
    parameter TXN_DATA_WIDTH = 32;
    parameter HBM_DATA_WIDTH = 8;
    parameter REQ_TYPE_WIDTH = 1;
    parameter BURST_LENGTH = 4;
    parameter BURST_SIZE = 5;
    parameter STACK_WIDTH = 1;
    parameter STACK_ID = 0;
    parameter AXI_PORT_WIDTH = 4;
    parameter ENGINE_ID = 0;
    parameter ADDR_WIDTH = 28;
    parameter HBM_ADDR_WIDTH_PER_AXI_PORT = 23;
    localparam AXI_ADDR_WIDTH = ADDR_WIDTH + AXI_PORT_WIDTH + STACK_WIDTH;
    localparam REQ_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + REQ_TYPE_WIDTH;

    // clock and reset
    reg clk;
    reg rst_n;
    // signal for upper level
    wire [REQ_WIDTH-1:0] req;
    reg [BURST_LENGTH-1:0] burst_len;
    reg req_valid; 
    wire req_rdy; 
    reg [TXN_DATA_WIDTH-1:0] wdata;
    reg wdata_valid;
    wire wdata_rdy;
    wire [TXN_DATA_WIDTH-1:0] rdata;
    wire rdata_valid;
    reg rdata_rdy;
    wire wresp_valid;
    wire [5:0] wresp_id;
    // write address channel
    wire [AXI_ADDR_WIDTH-1:0] axi_awaddr;
    wire axi_awvalid;
    wire [5:0] axi_awid;
    reg axi_awready;
    wire [1:0] axi_awburst;
    wire [2:0] axi_awsize;
    wire [BURST_LENGTH-1:0] axi_awlen;
    // write data channel
    wire [HBM_DATA_WIDTH-1:0] axi_wdata;
    wire [HBM_DATA_WIDTH/8-1:0] axi_wstrb;
    wire axi_wlast;
    wire axi_wvalid;
    reg axi_wready;
    // write response channel
    wire axi_bready;
    reg [5:0] axi_bid;
    reg [1:0] axi_bresp;
    reg axi_bvalid;
    // read address channel
    wire [AXI_ADDR_WIDTH-1:0] axi_araddr;
    wire axi_arvalid;
    wire [5:0] axi_arid;
    reg axi_arready;
    wire [1:0] axi_arburst; 
    wire [2:0] axi_arsize;
    wire [BURST_LENGTH-1:0] axi_arlen;
    // read data channel
    wire axi_rready;
    reg [5:0] axi_rid;
    reg [HBM_DATA_WIDTH-1:0] axi_rdata;
    reg [1:0] axi_rresp;
    reg axi_rlast;
    reg axi_rvalid;
    // start signal
    wire running;

    reg [ADDR_WIDTH-BURST_SIZE-1:0] req_addr;
    reg req_type;

    assign req = {req_addr, req_type};

    parameter READ = 0;
    parameter WRITE = 1;

    wr_engine #(
        .N(N),
        .ADDR_WIDTH(ADDR_WIDTH),
        .HBM_DATA_WIDTH(HBM_DATA_WIDTH),
        .TXN_DATA_WIDTH(TXN_DATA_WIDTH),
        .REQ_TYPE_WIDTH(REQ_TYPE_WIDTH),
        .BURST_LENGTH(BURST_LENGTH),
        .BURST_SIZE(BURST_SIZE),
        .STACK_WIDTH(STACK_WIDTH),
        .AXI_PORT_WIDTH(AXI_PORT_WIDTH),
        .STACK_ID(STACK_ID),
        .ENGINE_ID(ENGINE_ID)
    ) UUT (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // signal for upper level
        .req(req),
        .burst_length(burst_len),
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
        // AXI port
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
        // start signal
        .running(running)
    );

    always begin
        clk = 1;
        #5;
        clk = 0;
        #5;
    end

    initial begin
        $dumpfile("wr_engine_tb.vcd");
        $dumpvars(0, wr_engine_tb);
    end

    initial begin
        rst_n = 0;
        req_valid = 0;
        wdata_valid = 0;
        rdata_rdy = 0;
        axi_awready = 0;
        axi_arready = 0;
        axi_wready = 0;
        axi_bid = 0;
        axi_bresp = 0;
        axi_bvalid = 0;
        axi_rvalid = 0;
        axi_rlast = 0;
        axi_rdata = 0;
        axi_rresp = 0;
        axi_rid = 0;

        #11;
        rst_n = 1;

        #20
        req_valid = 1;
        burst_len = 4;
        req_type = WRITE;
        req_addr = 23'haaaaaa;
        axi_arready = 1;
        axi_awready = 1;
        axi_wready = 1;
        rdata_rdy = 1;

        #10;
        req_valid = 0;
        wdata = 32'h12345678;
        wdata_valid = 1;

        #10
        wdata_valid = 0;
        
        #20
        req_valid = 1;
        req_addr += 1;

        #10
        req_valid = 0;
        wdata = 32'h11223344;
        wdata_valid = 1;

        #10
        wdata_valid = 0;

        #20
        req_valid = 1;
        req_type = READ;
        req_addr = 23'haaaaaa;

        #10
        req_valid = 0;
        axi_bresp = 1;
        axi_bvalid = 1;

        #10
        axi_bvalid = 0;
        axi_bresp = 0;
        axi_bid = 0;

        #20
        req_valid = 1;
        req_addr += 1;

        #10
        req_valid = 0;

        #30
        axi_bvalid = 1;
        axi_bresp = 1;
        axi_bid = 1;
        req_valid = 1;
        req_type = WRITE;
        req_addr = 23'h555555;
        
        #10
        axi_bvalid = 0;
        axi_bresp = 0;
        req_addr += 1;
        wdata_valid = 1;
        wdata = 32'h15342664;

        #10
        req_type = READ;
        req_addr = 23'h555555;
        wdata = 32'h12478687;

        #10
        req_type = WRITE;
        req_addr = 23'h888888;

        #10
        req_type = READ;
        req_addr = 23'h555556;
        axi_bvalid = 1;
        axi_bresp = 1;
        axi_bid = 2;

        #10
        axi_bvalid = 0;
        axi_bresp = 0;
        axi_arready = 0;
        req_type = READ;
        req_addr = 23'h888888;

        #10
        wdata_valid = 0;

        #10
        axi_arready = 1;
        wdata_valid = 1;
        wdata = 32'h12564156;

        #10
        axi_bvalid = 1;
        axi_bresp = 1;
        axi_bid = 3;
        req_valid = 0;
        axi_rvalid = 1;
        axi_rresp = 1;
        axi_rdata = 8'h12;

        #10
        axi_bvalid = 0;
        axi_bresp = 0;
        axi_rvalid = 1;
        axi_rresp = 1;
        axi_rdata = 8'h34;

        #10
        wdata_valid = 0;
        axi_rvalid = 1;
        axi_rresp = 1;
        axi_rdata = 8'h56;

        #10
        axi_rvalid = 1;
        axi_rresp = 1;
        axi_rdata = 8'h78;
        axi_rlast = 1;

        #10
        axi_rvalid = 0;
        axi_rlast = 0;
        axi_wready = 0;
        axi_bvalid = 1;
        axi_bresp = 1;
        axi_bid = 4;

        #10
        axi_wready = 1;
        axi_bvalid = 0;
        axi_bresp = 0;

        #40
        axi_rvalid = 1;
        axi_rdata = 8'h64;

        #10
        axi_rdata = 8'h26;

        #10
        axi_rdata = 8'h34;

        #10
        axi_rdata = 8'h12;
        axi_rlast = 1;

        #10
        axi_rdata = 8'h87;
        axi_rlast = 0;

        #10
        axi_rdata = 8'h86;

        #10
        axi_rdata = 8'h47;

        #10
        axi_rdata = 8'h12;
        axi_rlast = 1;

        #10
        axi_rdata = 8'h56;
        axi_rlast = 0;

        #10
        axi_rdata = 8'h41;

        #10
        axi_rdata = 8'h56;

        #10
        axi_rdata = 8'h12;
        axi_rlast = 1;

        #10
        axi_rlast = 0;
        axi_rvalid = 0;

        #1000;
        $finish;
    end

endmodule
