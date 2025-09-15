`timescale 1ns / 1ps

module hbm_interface #(
    parameter TXN_DATA_WIDTH = 512, // data width in one txn
    parameter HBM_DATA_WIDTH = 256,
    parameter HBM_ADDR_WIDTH_PER_AXI_PORT = 23, // address width per AXI ports
    parameter REQ_TYPE_WIDTH = 1,
    parameter BURST_SIZE = 5,
    parameter BURST_LENGTH = 4,
    parameter AXI_PORT_NUM = 8, // number of active AXI ports
    parameter MAX_AXI_PORT_NUM = 16, // maximum of AXI ports
    parameter AXI_PORT_WIDTH = 4,
    parameter STACK_WIDTH = 1,
    localparam REQ_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + REQ_TYPE_WIDTH + BURST_LENGTH,
    parameter TCQ = 1
)(
    // clock and reset
    input HBM_REF_CLK_0,
    input APB_0_PCLK,
    input clk,
    input rst_n,
    input APB_0_PRESET_N,
    // port signal
    input [REQ_WIDTH-1:0] req_in [0:AXI_PORT_NUM-1],
    input req_valid [0:AXI_PORT_NUM-1],
    output req_rdy [0:AXI_PORT_NUM-1],
    input [TXN_DATA_WIDTH-1:0] wdata_in [0:AXI_PORT_NUM-1],
    input wdata_valid [0:AXI_PORT_NUM-1],
    output wdata_rdy [0:AXI_PORT_NUM-1],
    output [TXN_DATA_WIDTH-1:0] rdata_out [0:AXI_PORT_NUM-1],
    output rdata_valid [0:AXI_PORT_NUM-1],
    input rdata_rdy [0:AXI_PORT_NUM-1],
    output wresp_valid [0:AXI_PORT_NUM-1],
    output [5:0] wresp_id [0:AXI_PORT_NUM-1],
    // temp
    output DRAM_0_STAT_CATTRIP,
    output [6:0] DRAM_0_STAT_TEMP,
    // start signal
    output reg running, // need reset
    // debug
    output [32:0] d_axi_araddr [0:MAX_AXI_PORT_NUM-1],
    output d_axi_arready [0:MAX_AXI_PORT_NUM-1]
    );

    localparam AXI_ADDR_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + AXI_PORT_WIDTH + STACK_WIDTH + BURST_SIZE;
    localparam N = TXN_DATA_WIDTH / HBM_DATA_WIDTH;

    // write addr
    wire [AXI_ADDR_WIDTH-1:0] axi_awaddr [0:MAX_AXI_PORT_NUM-1];
    wire axi_awvalid [0:MAX_AXI_PORT_NUM-1];
    wire [3:0] axi_awlen [0:MAX_AXI_PORT_NUM-1];
    wire [1:0] axi_awburst [0:MAX_AXI_PORT_NUM-1];
    wire [5:0] axi_awid [0:MAX_AXI_PORT_NUM-1];
    wire [2:0] axi_awsize [0:MAX_AXI_PORT_NUM-1];
    wire axi_awready [0:MAX_AXI_PORT_NUM-1];
    // write data
    wire [HBM_DATA_WIDTH-1:0] axi_wdata [0:MAX_AXI_PORT_NUM-1];
    wire axi_wlast [0:MAX_AXI_PORT_NUM-1];
    wire [HBM_DATA_WIDTH/8-1:0] axi_wstrb [0:MAX_AXI_PORT_NUM-1];
    wire axi_wvalid [0:MAX_AXI_PORT_NUM-1];
    wire axi_wready [0:MAX_AXI_PORT_NUM-1];
    // write response
    wire axi_bready [0:MAX_AXI_PORT_NUM-1];
    wire [5:0] axi_bid [0:MAX_AXI_PORT_NUM-1];
    wire [1:0] axi_bresp [0:MAX_AXI_PORT_NUM-1];
    wire axi_bvalid [0:MAX_AXI_PORT_NUM-1];
    // read addr
    wire [AXI_ADDR_WIDTH-1:0] axi_araddr [0:MAX_AXI_PORT_NUM-1];
    wire axi_arvalid [0:MAX_AXI_PORT_NUM-1];
    wire [3:0] axi_arlen [0:MAX_AXI_PORT_NUM-1];
    wire [1:0] axi_arburst [0:MAX_AXI_PORT_NUM-1];
    wire [5:0] axi_arid [0:MAX_AXI_PORT_NUM-1];
    wire [2:0] axi_arsize [0:MAX_AXI_PORT_NUM-1];
    wire axi_arready [0:MAX_AXI_PORT_NUM-1];
    // read response
    wire axi_rready [0:MAX_AXI_PORT_NUM-1];
    wire [5:0] axi_rid [0:MAX_AXI_PORT_NUM-1];
    wire [HBM_DATA_WIDTH-1:0] axi_rdata [0:MAX_AXI_PORT_NUM-1];
    wire [1:0] axi_rresp [0:MAX_AXI_PORT_NUM-1];
    wire axi_rlast [0:MAX_AXI_PORT_NUM-1];
    wire axi_rvalid [0:MAX_AXI_PORT_NUM-1];

    // APB
    wire [31:0] APB_0_PWDATA = 32'h0;
    wire [21:0] APB_0_PADDR = 22'h0;
    wire APB_0_PENABLE = 1'b0;
    wire APB_0_PSEL = 1'b0;
    wire APB_0_PWRITE = 1'b0;
    wire [31:0] APB_0_PRDATA;
    wire APB_0_PREADY;
    wire APB_0_PSLVERR;

    // reset tree
    // (* keep = "true" *) reg rst_axi_g0_n;
    // (* keep = "true" *) reg rst_axi_g1_n;
    // (* keep = "true" *) reg rst_axi_g2_n;
    // (* keep = "true" *) reg rst_axi_g3_n;

    // (* keep = "true" *) reg rst_axi_g0_p0_n;
    // (* keep = "true" *) reg rst_axi_g0_p1_n;
    // (* keep = "true" *) reg rst_axi_g0_p2_n;
    // (* keep = "true" *) reg rst_axi_g0_p3_n;
    // (* keep = "true" *) reg rst_axi_g1_p0_n;
    // (* keep = "true" *) reg rst_axi_g1_p1_n;
    // (* keep = "true" *) reg rst_axi_g1_p2_n;
    // (* keep = "true" *) reg rst_axi_g1_p3_n;
    // (* keep = "true" *) reg rst_axi_g2_p0_n;
    // (* keep = "true" *) reg rst_axi_g2_p1_n;
    // (* keep = "true" *) reg rst_axi_g2_p2_n;
    // (* keep = "true" *) reg rst_axi_g2_p3_n;
    // (* keep = "true" *) reg rst_axi_g3_p0_n;
    // (* keep = "true" *) reg rst_axi_g3_p1_n;
    // (* keep = "true" *) reg rst_axi_g3_p2_n;
    // (* keep = "true" *) reg rst_axi_g3_p3_n;

    // always @(posedge clk) begin
    //     rst_axi_g0_n <= #TCQ rst_n;
    //     rst_axi_g0_p0_n <= #TCQ rst_axi_g0_n;
    //     rst_axi_g0_p1_n <= #TCQ rst_axi_g0_n;
    //     rst_axi_g0_p2_n <= #TCQ rst_axi_g0_n;
    //     rst_axi_g0_p3_n <= #TCQ rst_axi_g0_n;
    // end

    // always @(posedge clk) begin
    //     rst_axi_g1_n <= #TCQ rst_n;
    //     rst_axi_g1_p0_n <= #TCQ rst_axi_g1_n;
    //     rst_axi_g1_p1_n <= #TCQ rst_axi_g1_n;
    //     rst_axi_g1_p2_n <= #TCQ rst_axi_g1_n;
    //     rst_axi_g1_p3_n <= #TCQ rst_axi_g1_n;
    // end

    // always @(posedge clk) begin
    //     rst_axi_g2_n <= #TCQ rst_n;
    //     rst_axi_g2_p0_n <= #TCQ rst_axi_g2_n;
    //     rst_axi_g2_p1_n <= #TCQ rst_axi_g2_n;
    //     rst_axi_g2_p2_n <= #TCQ rst_axi_g2_n;
    //     rst_axi_g2_p3_n <= #TCQ rst_axi_g2_n;
    // end

    // always @(posedge clk) begin
    //     rst_axi_g3_n <= #TCQ rst_n;
    //     rst_axi_g3_p0_n <= #TCQ rst_axi_g3_n;
    //     rst_axi_g3_p1_n <= #TCQ rst_axi_g3_n;
    //     rst_axi_g3_p2_n <= #TCQ rst_axi_g3_n;
    //     rst_axi_g3_p3_n <= #TCQ rst_axi_g3_n;
    // end

    // (* keep = "true" *) wire rst_wr_engine_n [0:MAX_AXI_PORT_NUM-1];
    // (* keep = "true" *) reg rst_axi_n [0:MAX_AXI_PORT_NUM-1];

    // assign rst_wr_engine_n[0] = rst_axi_g0_p0_n;
    // assign rst_wr_engine_n[1] = rst_axi_g0_p1_n;
    // assign rst_wr_engine_n[2] = rst_axi_g0_p2_n;
    // assign rst_wr_engine_n[3] = rst_axi_g0_p3_n;
    // assign rst_wr_engine_n[4] = rst_axi_g1_p0_n;
    // assign rst_wr_engine_n[5] = rst_axi_g1_p1_n;
    // assign rst_wr_engine_n[6] = rst_axi_g1_p2_n;
    // assign rst_wr_engine_n[7] = rst_axi_g1_p3_n;
    // assign rst_wr_engine_n[8] = rst_axi_g2_p0_n;
    // assign rst_wr_engine_n[9] = rst_axi_g2_p1_n;
    // assign rst_wr_engine_n[10] = rst_axi_g2_p2_n;
    // assign rst_wr_engine_n[11] = rst_axi_g2_p3_n;
    // assign rst_wr_engine_n[12] = rst_axi_g3_p0_n;
    // assign rst_wr_engine_n[13] = rst_axi_g3_p1_n;
    // assign rst_wr_engine_n[14] = rst_axi_g3_p2_n;
    // assign rst_wr_engine_n[15] = rst_axi_g3_p3_n;

    // always @(posedge clk) begin
    //     rst_axi_n[0] <= #TCQ rst_axi_g0_p0_n;
    //     rst_axi_n[1] <= #TCQ rst_axi_g0_p1_n;
    //     rst_axi_n[2] <= #TCQ rst_axi_g0_p2_n;
    //     rst_axi_n[3] <= #TCQ rst_axi_g0_p3_n;
    //     rst_axi_n[4] <= #TCQ rst_axi_g1_p0_n;
    //     rst_axi_n[5] <= #TCQ rst_axi_g1_p1_n;
    //     rst_axi_n[6] <= #TCQ rst_axi_g1_p2_n;
    //     rst_axi_n[7] <= #TCQ rst_axi_g1_p3_n;
    //     rst_axi_n[8] <= #TCQ rst_axi_g2_p0_n;
    //     rst_axi_n[9] <= #TCQ rst_axi_g2_p1_n;
    //     rst_axi_n[10] <= #TCQ rst_axi_g2_p2_n;
    //     rst_axi_n[11] <= #TCQ rst_axi_g2_p3_n;
    //     rst_axi_n[12] <= #TCQ rst_axi_g3_p0_n;
    //     rst_axi_n[13] <= #TCQ rst_axi_g3_p1_n;
    //     rst_axi_n[14] <= #TCQ rst_axi_g3_p2_n;
    //     rst_axi_n[15] <= #TCQ rst_axi_g3_p3_n; 
    // end

    assign d_axi_araddr = axi_araddr;
    assign d_axi_arready = axi_arready;

    // start signal
    wire wr_engine_running [0:AXI_PORT_NUM-1];
    wire apb_complete_0;
    reg internal_running;

    // CDC reg
    reg apb_complete_0_r1;
    reg apb_complete_0_r2;

    always @(posedge clk) begin
        if (~rst_n) begin
            apb_complete_0_r1 <= #TCQ 1'b0;
            apb_complete_0_r2 <= #TCQ 1'b0;
        end
        else begin
            apb_complete_0_r1 <= #TCQ apb_complete_0;
            apb_complete_0_r2 <= #TCQ apb_complete_0_r1;
        end
    end

    integer k;
    always @(*) begin
        internal_running = 1;
        
        for (k = 0; k < AXI_PORT_NUM; k++) begin
            if ((~apb_complete_0_r2) || (~wr_engine_running[k])) begin
                internal_running = 0;
                break;
            end
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            running <= #TCQ 0;
        end
        else begin
            running <= #TCQ internal_running;
        end
    end

    genvar i;
    genvar j;
    generate
        for (i = 0; i < AXI_PORT_NUM; i++) begin: wr_eng_set
            wr_engine #(
                .N(N),
                .HBM_ADDR_WIDTH_PER_AXI_PORT(HBM_ADDR_WIDTH_PER_AXI_PORT),
                .HBM_DATA_WIDTH(HBM_DATA_WIDTH),
                .TXN_DATA_WIDTH(TXN_DATA_WIDTH),
                .REQ_TYPE_WIDTH(REQ_TYPE_WIDTH),
                .BURST_LENGTH(BURST_LENGTH),
                .BURST_SIZE(BURST_SIZE),
                .STACK_WIDTH(STACK_WIDTH),
                .AXI_PORT_WIDTH(AXI_PORT_WIDTH),
                .STACK_ID(0),
                .ENGINE_ID(i),
                .TCQ(TCQ)
            ) wr_engine_i (
                .clk(clk),
                .rst_n(rst_n),
                .req(req_in[i]),
                .req_valid(req_valid[i]),
                .req_rdy(req_rdy[i]),
                .wdata(wdata_in[i]),
                .wdata_valid(wdata_valid[i]),
                .rdata(rdata_out[i]),
                .rdata_valid(rdata_valid[i]),
                .rdata_rdy(rdata_rdy[i]),
                .wresp_valid(wresp_valid[i]),
                .wresp_id(wresp_id[i]),
                .axi_awaddr(axi_awaddr[i]),
                .axi_awvalid(axi_awvalid[i]),
                .axi_awready(axi_awready[i]),
                .axi_awid(axi_awid[i]),
                .axi_awburst(axi_awburst[i]),
                .axi_awsize(axi_awsize[i]),
                .axi_awlen(axi_awlen[i]),
                .axi_araddr(axi_araddr[i]),
                .axi_arvalid(axi_arvalid[i]),
                .axi_arready(axi_arready[i]),
                .axi_arid(axi_arid[i]),
                .axi_arburst(axi_arburst[i]),
                .axi_arsize(axi_arsize[i]),
                .axi_arlen(axi_arlen[i]),
                .axi_wdata(axi_wdata[i]),
                .axi_wstrb(axi_wstrb[i]),
                .axi_wlast(axi_wlast[i]),
                .axi_wvalid(axi_wvalid[i]),
                .axi_wready(axi_wready[i]),
                .axi_bready(axi_bready[i]),
                .axi_bid(axi_bid[i]),
                .axi_bresp(axi_bresp[i]),
                .axi_bvalid(axi_bvalid[i]),
                .axi_rready(axi_rready[i]),
                .axi_rid(axi_rid[i]),
                .axi_rdata(axi_rdata[i]),
                .axi_rresp(axi_rresp[i]),
                .axi_rlast(axi_rlast[i]),
                .axi_rvalid(axi_rvalid[i]),
                .running(wr_engine_running[i])
            );
        end

        for (j = AXI_PORT_NUM; j < MAX_AXI_PORT_NUM; j++) begin
            assign axi_awvalid[j] = 0;
            assign axi_arvalid[j] = 0;
            assign axi_wvalid[j] = 0;
            assign axi_rready[j] = 0;
            assign axi_bready[j] = 0;
        end
    endgenerate 

    hbm_0 hbm_i (
        .HBM_REF_CLK_0(HBM_REF_CLK_0),
        // port 0 signals
        .AXI_00_ACLK(clk),
        .AXI_00_ARESET_N(rst_n),
        .AXI_00_ARADDR(axi_araddr[0]),
        .AXI_00_ARBURST(axi_arburst[0]),
        .AXI_00_ARID(axi_arid[0]),
        .AXI_00_ARLEN(axi_arlen[0]),
        .AXI_00_ARREADY(axi_arready[0]),
        .AXI_00_ARSIZE(axi_arsize[0]),
        .AXI_00_ARVALID(axi_arvalid[0]),
        .AXI_00_AWADDR(axi_awaddr[0]),
        .AXI_00_AWBURST(axi_awburst[0]),
        .AXI_00_AWID(axi_awid[0]),
        .AXI_00_AWLEN(axi_awlen[0]),
        .AXI_00_AWREADY(axi_awready[0]),
        .AXI_00_AWSIZE(axi_awsize[0]),
        .AXI_00_AWVALID(axi_awvalid[0]),
        .AXI_00_BID(axi_bid[0]),
        .AXI_00_BREADY(axi_bready[0]),
        .AXI_00_BRESP(axi_bresp[0]),
        .AXI_00_BVALID(axi_bvalid[0]),
        .AXI_00_RDATA(axi_rdata[0]),
        .AXI_00_RID(axi_rid[0]),
        .AXI_00_RLAST(axi_rlast[0]),
        .AXI_00_RREADY(axi_rready[0]),
        .AXI_00_RRESP(axi_rresp[0]),
        .AXI_00_RVALID(axi_rvalid[0]),
        .AXI_00_WDATA(axi_wdata[0]),
        .AXI_00_WLAST(axi_wlast[0]),
        .AXI_00_WREADY(axi_wready[0]),
        .AXI_00_WSTRB(axi_wstrb[0]),
        .AXI_00_WVALID(axi_wvalid[0]),
        // port 1 signals
        .AXI_01_ACLK(clk),
        .AXI_01_ARESET_N(rst_n),
        .AXI_01_ARADDR(axi_araddr[1]),
        .AXI_01_ARBURST(axi_arburst[1]),
        .AXI_01_ARID(axi_arid[1]),
        .AXI_01_ARLEN(axi_arlen[1]),
        .AXI_01_ARREADY(axi_arready[1]),
        .AXI_01_ARSIZE(axi_arsize[1]),
        .AXI_01_ARVALID(axi_arvalid[1]),
        .AXI_01_AWADDR(axi_awaddr[1]),
        .AXI_01_AWBURST(axi_awburst[1]),
        .AXI_01_AWID(axi_awid[1]),
        .AXI_01_AWLEN(axi_awlen[1]),
        .AXI_01_AWREADY(axi_awready[1]),
        .AXI_01_AWSIZE(axi_awsize[1]),
        .AXI_01_AWVALID(axi_awvalid[1]),
        .AXI_01_BID(axi_bid[1]),
        .AXI_01_BREADY(axi_bready[1]),
        .AXI_01_BRESP(axi_bresp[1]),
        .AXI_01_BVALID(axi_bvalid[1]),
        .AXI_01_RDATA(axi_rdata[1]),
        .AXI_01_RID(axi_rid[1]),
        .AXI_01_RLAST(axi_rlast[1]),
        .AXI_01_RREADY(axi_rready[1]),
        .AXI_01_RRESP(axi_rresp[1]),
        .AXI_01_RVALID(axi_rvalid[1]),
        .AXI_01_WDATA(axi_wdata[1]),
        .AXI_01_WLAST(axi_wlast[1]),
        .AXI_01_WREADY(axi_wready[1]),
        .AXI_01_WSTRB(axi_wstrb[1]),
        .AXI_01_WVALID(axi_wvalid[1]),
        // port 2 signals
        .AXI_02_ACLK(clk),
        .AXI_02_ARESET_N(rst_n),
        .AXI_02_ARADDR(axi_araddr[2]),
        .AXI_02_ARBURST(axi_arburst[2]),
        .AXI_02_ARID(axi_arid[2]),
        .AXI_02_ARLEN(axi_arlen[2]),
        .AXI_02_ARREADY(axi_arready[2]),
        .AXI_02_ARSIZE(axi_arsize[2]),
        .AXI_02_ARVALID(axi_arvalid[2]),
        .AXI_02_AWADDR(axi_awaddr[2]),
        .AXI_02_AWBURST(axi_awburst[2]),
        .AXI_02_AWID(axi_awid[2]),
        .AXI_02_AWLEN(axi_awlen[2]),
        .AXI_02_AWREADY(axi_awready[2]),
        .AXI_02_AWSIZE(axi_awsize[2]),
        .AXI_02_AWVALID(axi_awvalid[2]),
        .AXI_02_BID(axi_bid[2]),
        .AXI_02_BREADY(axi_bready[2]),
        .AXI_02_BRESP(axi_bresp[2]),
        .AXI_02_BVALID(axi_bvalid[2]),
        .AXI_02_RDATA(axi_rdata[2]),
        .AXI_02_RID(axi_rid[2]),
        .AXI_02_RLAST(axi_rlast[2]),
        .AXI_02_RREADY(axi_rready[2]),
        .AXI_02_RRESP(axi_rresp[2]),
        .AXI_02_RVALID(axi_rvalid[2]),
        .AXI_02_WDATA(axi_wdata[2]),
        .AXI_02_WLAST(axi_wlast[2]),
        .AXI_02_WREADY(axi_wready[2]),
        .AXI_02_WSTRB(axi_wstrb[2]),
        .AXI_02_WVALID(axi_wvalid[2]),
        // port 3 signals
        .AXI_03_ACLK(clk),
        .AXI_03_ARESET_N(rst_n),
        .AXI_03_ARADDR(axi_araddr[3]),
        .AXI_03_ARBURST(axi_arburst[3]),
        .AXI_03_ARID(axi_arid[3]),
        .AXI_03_ARLEN(axi_arlen[3]),
        .AXI_03_ARREADY(axi_arready[3]),
        .AXI_03_ARSIZE(axi_arsize[3]),
        .AXI_03_ARVALID(axi_arvalid[3]),
        .AXI_03_AWADDR(axi_awaddr[3]),
        .AXI_03_AWBURST(axi_awburst[3]),
        .AXI_03_AWID(axi_awid[3]),
        .AXI_03_AWLEN(axi_awlen[3]),
        .AXI_03_AWREADY(axi_awready[3]),
        .AXI_03_AWSIZE(axi_awsize[3]),
        .AXI_03_AWVALID(axi_awvalid[3]),
        .AXI_03_BID(axi_bid[3]),
        .AXI_03_BREADY(axi_bready[3]),
        .AXI_03_BRESP(axi_bresp[3]),
        .AXI_03_BVALID(axi_bvalid[3]),
        .AXI_03_RDATA(axi_rdata[3]),
        .AXI_03_RID(axi_rid[3]),
        .AXI_03_RLAST(axi_rlast[3]),
        .AXI_03_RREADY(axi_rready[3]),
        .AXI_03_RRESP(axi_rresp[3]),
        .AXI_03_RVALID(axi_rvalid[3]),
        .AXI_03_WDATA(axi_wdata[3]),
        .AXI_03_WLAST(axi_wlast[3]),
        .AXI_03_WREADY(axi_wready[3]),
        .AXI_03_WSTRB(axi_wstrb[3]),
        .AXI_03_WVALID(axi_wvalid[3]),
        // port 4 signals
        .AXI_04_ACLK(clk),
        .AXI_04_ARESET_N(rst_n),
        .AXI_04_ARADDR(axi_araddr[4]),
        .AXI_04_ARBURST(axi_arburst[4]),
        .AXI_04_ARID(axi_arid[4]),
        .AXI_04_ARLEN(axi_arlen[4]),
        .AXI_04_ARREADY(axi_arready[4]),
        .AXI_04_ARSIZE(axi_arsize[4]),
        .AXI_04_ARVALID(axi_arvalid[4]),
        .AXI_04_AWADDR(axi_awaddr[4]),
        .AXI_04_AWBURST(axi_awburst[4]),
        .AXI_04_AWID(axi_awid[4]),
        .AXI_04_AWLEN(axi_awlen[4]),
        .AXI_04_AWREADY(axi_awready[4]),
        .AXI_04_AWSIZE(axi_awsize[4]),
        .AXI_04_AWVALID(axi_awvalid[4]),
        .AXI_04_BID(axi_bid[4]),
        .AXI_04_BREADY(axi_bready[4]),
        .AXI_04_BRESP(axi_bresp[4]),
        .AXI_04_BVALID(axi_bvalid[4]),
        .AXI_04_RDATA(axi_rdata[4]),
        .AXI_04_RID(axi_rid[4]),
        .AXI_04_RLAST(axi_rlast[4]),
        .AXI_04_RREADY(axi_rready[4]),
        .AXI_04_RRESP(axi_rresp[4]),
        .AXI_04_RVALID(axi_rvalid[4]),
        .AXI_04_WDATA(axi_wdata[4]),
        .AXI_04_WLAST(axi_wlast[4]),
        .AXI_04_WREADY(axi_wready[4]),
        .AXI_04_WSTRB(axi_wstrb[4]),
        .AXI_04_WVALID(axi_wvalid[4]),
        // port 5 signals
        .AXI_05_ACLK(clk),
        .AXI_05_ARESET_N(rst_n),
        .AXI_05_ARADDR(axi_araddr[5]),
        .AXI_05_ARBURST(axi_arburst[5]),
        .AXI_05_ARID(axi_arid[5]),
        .AXI_05_ARLEN(axi_arlen[5]),
        .AXI_05_ARREADY(axi_arready[5]),
        .AXI_05_ARSIZE(axi_arsize[5]),
        .AXI_05_ARVALID(axi_arvalid[5]),
        .AXI_05_AWADDR(axi_awaddr[5]),
        .AXI_05_AWBURST(axi_awburst[5]),
        .AXI_05_AWID(axi_awid[5]),
        .AXI_05_AWLEN(axi_awlen[5]),
        .AXI_05_AWREADY(axi_awready[5]),
        .AXI_05_AWSIZE(axi_awsize[5]),
        .AXI_05_AWVALID(axi_awvalid[5]),
        .AXI_05_BID(axi_bid[5]),
        .AXI_05_BREADY(axi_bready[5]),
        .AXI_05_BRESP(axi_bresp[5]),
        .AXI_05_BVALID(axi_bvalid[5]),
        .AXI_05_RDATA(axi_rdata[5]),
        .AXI_05_RID(axi_rid[5]),
        .AXI_05_RLAST(axi_rlast[5]),
        .AXI_05_RREADY(axi_rready[5]),
        .AXI_05_RRESP(axi_rresp[5]),
        .AXI_05_RVALID(axi_rvalid[5]),
        .AXI_05_WDATA(axi_wdata[5]),
        .AXI_05_WLAST(axi_wlast[5]),
        .AXI_05_WREADY(axi_wready[5]),
        .AXI_05_WSTRB(axi_wstrb[5]),
        .AXI_05_WVALID(axi_wvalid[5]),
        // port 6 signals
        .AXI_06_ACLK(clk),
        .AXI_06_ARESET_N(rst_n),
        .AXI_06_ARADDR(axi_araddr[6]),
        .AXI_06_ARBURST(axi_arburst[6]),
        .AXI_06_ARID(axi_arid[6]),
        .AXI_06_ARLEN(axi_arlen[6]),
        .AXI_06_ARREADY(axi_arready[6]),
        .AXI_06_ARSIZE(axi_arsize[6]),
        .AXI_06_ARVALID(axi_arvalid[6]),
        .AXI_06_AWADDR(axi_awaddr[6]),
        .AXI_06_AWBURST(axi_awburst[6]),
        .AXI_06_AWID(axi_awid[6]),
        .AXI_06_AWLEN(axi_awlen[6]),
        .AXI_06_AWREADY(axi_awready[6]),
        .AXI_06_AWSIZE(axi_awsize[6]),
        .AXI_06_AWVALID(axi_awvalid[6]),
        .AXI_06_BID(axi_bid[6]),
        .AXI_06_BREADY(axi_bready[6]),
        .AXI_06_BRESP(axi_bresp[6]),
        .AXI_06_BVALID(axi_bvalid[6]),
        .AXI_06_RDATA(axi_rdata[6]),
        .AXI_06_RID(axi_rid[6]),
        .AXI_06_RLAST(axi_rlast[6]),
        .AXI_06_RREADY(axi_rready[6]),
        .AXI_06_RRESP(axi_rresp[6]),
        .AXI_06_RVALID(axi_rvalid[6]),
        .AXI_06_WDATA(axi_wdata[6]),
        .AXI_06_WLAST(axi_wlast[6]),
        .AXI_06_WREADY(axi_wready[6]),
        .AXI_06_WSTRB(axi_wstrb[6]),
        .AXI_06_WVALID(axi_wvalid[6]),
        // port 7 signals
        .AXI_07_ACLK(clk),
        .AXI_07_ARESET_N(rst_n),
        .AXI_07_ARADDR(axi_araddr[7]),
        .AXI_07_ARBURST(axi_arburst[7]),
        .AXI_07_ARID(axi_arid[7]),
        .AXI_07_ARLEN(axi_arlen[7]),
        .AXI_07_ARREADY(axi_arready[7]),
        .AXI_07_ARSIZE(axi_arsize[7]),
        .AXI_07_ARVALID(axi_arvalid[7]),
        .AXI_07_AWADDR(axi_awaddr[7]),
        .AXI_07_AWBURST(axi_awburst[7]),
        .AXI_07_AWID(axi_awid[7]),
        .AXI_07_AWLEN(axi_awlen[7]),
        .AXI_07_AWREADY(axi_awready[7]),
        .AXI_07_AWSIZE(axi_awsize[7]),
        .AXI_07_AWVALID(axi_awvalid[7]),
        .AXI_07_BID(axi_bid[7]),
        .AXI_07_BREADY(axi_bready[7]),
        .AXI_07_BRESP(axi_bresp[7]),
        .AXI_07_BVALID(axi_bvalid[7]),
        .AXI_07_RDATA(axi_rdata[7]),
        .AXI_07_RID(axi_rid[7]),
        .AXI_07_RLAST(axi_rlast[7]),
        .AXI_07_RREADY(axi_rready[7]),
        .AXI_07_RRESP(axi_rresp[7]),
        .AXI_07_RVALID(axi_rvalid[7]),
        .AXI_07_WDATA(axi_wdata[7]),
        .AXI_07_WLAST(axi_wlast[7]),
        .AXI_07_WREADY(axi_wready[7]),
        .AXI_07_WSTRB(axi_wstrb[7]),
        .AXI_07_WVALID(axi_wvalid[7]),
        // port 0 signals
        .AXI_08_ACLK(clk),
        .AXI_08_ARESET_N(rst_n),
        .AXI_08_ARADDR(axi_araddr[8]),
        .AXI_08_ARBURST(axi_arburst[8]),
        .AXI_08_ARID(axi_arid[8]),
        .AXI_08_ARLEN(axi_arlen[8]),
        .AXI_08_ARREADY(axi_arready[8]),
        .AXI_08_ARSIZE(axi_arsize[8]),
        .AXI_08_ARVALID(axi_arvalid[8]),
        .AXI_08_AWADDR(axi_awaddr[8]),
        .AXI_08_AWBURST(axi_awburst[8]),
        .AXI_08_AWID(axi_awid[8]),
        .AXI_08_AWLEN(axi_awlen[8]),
        .AXI_08_AWREADY(axi_awready[8]),
        .AXI_08_AWSIZE(axi_awsize[8]),
        .AXI_08_AWVALID(axi_awvalid[8]),
        .AXI_08_BID(axi_bid[8]),
        .AXI_08_BREADY(axi_bready[8]),
        .AXI_08_BRESP(axi_bresp[8]),
        .AXI_08_BVALID(axi_bvalid[8]),
        .AXI_08_RDATA(axi_rdata[8]),
        .AXI_08_RID(axi_rid[8]),
        .AXI_08_RLAST(axi_rlast[8]),
        .AXI_08_RREADY(axi_rready[8]),
        .AXI_08_RRESP(axi_rresp[8]),
        .AXI_08_RVALID(axi_rvalid[8]),
        .AXI_08_WDATA(axi_wdata[8]),
        .AXI_08_WLAST(axi_wlast[8]),
        .AXI_08_WREADY(axi_wready[8]),
        .AXI_08_WSTRB(axi_wstrb[8]),
        .AXI_08_WVALID(axi_wvalid[8]),
        // port 9 signals
        .AXI_09_ACLK(clk),
        .AXI_09_ARESET_N(rst_n),
        .AXI_09_ARADDR(axi_araddr[9]),
        .AXI_09_ARBURST(axi_arburst[9]),
        .AXI_09_ARID(axi_arid[9]),
        .AXI_09_ARLEN(axi_arlen[9]),
        .AXI_09_ARREADY(axi_arready[9]),
        .AXI_09_ARSIZE(axi_arsize[9]),
        .AXI_09_ARVALID(axi_arvalid[9]),
        .AXI_09_AWADDR(axi_awaddr[9]),
        .AXI_09_AWBURST(axi_awburst[9]),
        .AXI_09_AWID(axi_awid[9]),
        .AXI_09_AWLEN(axi_awlen[9]),
        .AXI_09_AWREADY(axi_awready[9]),
        .AXI_09_AWSIZE(axi_awsize[9]),
        .AXI_09_AWVALID(axi_awvalid[9]),
        .AXI_09_BID(axi_bid[9]),
        .AXI_09_BREADY(axi_bready[9]),
        .AXI_09_BRESP(axi_bresp[9]),
        .AXI_09_BVALID(axi_bvalid[9]),
        .AXI_09_RDATA(axi_rdata[9]),
        .AXI_09_RID(axi_rid[9]),
        .AXI_09_RLAST(axi_rlast[9]),
        .AXI_09_RREADY(axi_rready[9]),
        .AXI_09_RRESP(axi_rresp[9]),
        .AXI_09_RVALID(axi_rvalid[9]),
        .AXI_09_WDATA(axi_wdata[9]),
        .AXI_09_WLAST(axi_wlast[9]),
        .AXI_09_WREADY(axi_wready[9]),
        .AXI_09_WSTRB(axi_wstrb[9]),
        .AXI_09_WVALID(axi_wvalid[9]),
        // port 10 signals
        .AXI_10_ACLK(clk),
        .AXI_10_ARESET_N(rst_n),
        .AXI_10_ARADDR(axi_araddr[10]),
        .AXI_10_ARBURST(axi_arburst[10]),
        .AXI_10_ARID(axi_arid[10]),
        .AXI_10_ARLEN(axi_arlen[10]),
        .AXI_10_ARREADY(axi_arready[10]),
        .AXI_10_ARSIZE(axi_arsize[10]),
        .AXI_10_ARVALID(axi_arvalid[10]),
        .AXI_10_AWADDR(axi_awaddr[10]),
        .AXI_10_AWBURST(axi_awburst[10]),
        .AXI_10_AWID(axi_awid[10]),
        .AXI_10_AWLEN(axi_awlen[10]),
        .AXI_10_AWREADY(axi_awready[10]),
        .AXI_10_AWSIZE(axi_awsize[10]),
        .AXI_10_AWVALID(axi_awvalid[10]),
        .AXI_10_BID(axi_bid[10]),
        .AXI_10_BREADY(axi_bready[10]),
        .AXI_10_BRESP(axi_bresp[10]),
        .AXI_10_BVALID(axi_bvalid[10]),
        .AXI_10_RDATA(axi_rdata[10]),
        .AXI_10_RID(axi_rid[10]),
        .AXI_10_RLAST(axi_rlast[10]),
        .AXI_10_RREADY(axi_rready[10]),
        .AXI_10_RRESP(axi_rresp[10]),
        .AXI_10_RVALID(axi_rvalid[10]),
        .AXI_10_WDATA(axi_wdata[10]),
        .AXI_10_WLAST(axi_wlast[10]),
        .AXI_10_WREADY(axi_wready[10]),
        .AXI_10_WSTRB(axi_wstrb[10]),
        .AXI_10_WVALID(axi_wvalid[10]),
        // port 11 signals
        .AXI_11_ACLK(clk),
        .AXI_11_ARESET_N(rst_n),
        .AXI_11_ARADDR(axi_araddr[11]),
        .AXI_11_ARBURST(axi_arburst[11]),
        .AXI_11_ARID(axi_arid[11]),
        .AXI_11_ARLEN(axi_arlen[11]),
        .AXI_11_ARREADY(axi_arready[11]),
        .AXI_11_ARSIZE(axi_arsize[11]),
        .AXI_11_ARVALID(axi_arvalid[11]),
        .AXI_11_AWADDR(axi_awaddr[11]),
        .AXI_11_AWBURST(axi_awburst[11]),
        .AXI_11_AWID(axi_awid[11]),
        .AXI_11_AWLEN(axi_awlen[11]),
        .AXI_11_AWREADY(axi_awready[11]),
        .AXI_11_AWSIZE(axi_awsize[11]),
        .AXI_11_AWVALID(axi_awvalid[11]),
        .AXI_11_BID(axi_bid[11]),
        .AXI_11_BREADY(axi_bready[11]),
        .AXI_11_BRESP(axi_bresp[11]),
        .AXI_11_BVALID(axi_bvalid[11]),
        .AXI_11_RDATA(axi_rdata[11]),
        .AXI_11_RID(axi_rid[11]),
        .AXI_11_RLAST(axi_rlast[11]),
        .AXI_11_RREADY(axi_rready[11]),
        .AXI_11_RRESP(axi_rresp[11]),
        .AXI_11_RVALID(axi_rvalid[11]),
        .AXI_11_WDATA(axi_wdata[11]),
        .AXI_11_WLAST(axi_wlast[11]),
        .AXI_11_WREADY(axi_wready[11]),
        .AXI_11_WSTRB(axi_wstrb[11]),
        .AXI_11_WVALID(axi_wvalid[11]),
        // port 12 signals
        .AXI_12_ACLK(clk),
        .AXI_12_ARESET_N(rst_n),
        .AXI_12_ARADDR(axi_araddr[12]),
        .AXI_12_ARBURST(axi_arburst[12]),
        .AXI_12_ARID(axi_arid[12]),
        .AXI_12_ARLEN(axi_arlen[12]),
        .AXI_12_ARREADY(axi_arready[12]),
        .AXI_12_ARSIZE(axi_arsize[12]),
        .AXI_12_ARVALID(axi_arvalid[12]),
        .AXI_12_AWADDR(axi_awaddr[12]),
        .AXI_12_AWBURST(axi_awburst[12]),
        .AXI_12_AWID(axi_awid[12]),
        .AXI_12_AWLEN(axi_awlen[12]),
        .AXI_12_AWREADY(axi_awready[12]),
        .AXI_12_AWSIZE(axi_awsize[12]),
        .AXI_12_AWVALID(axi_awvalid[12]),
        .AXI_12_BID(axi_bid[12]),
        .AXI_12_BREADY(axi_bready[12]),
        .AXI_12_BRESP(axi_bresp[12]),
        .AXI_12_BVALID(axi_bvalid[12]),
        .AXI_12_RDATA(axi_rdata[12]),
        .AXI_12_RID(axi_rid[12]),
        .AXI_12_RLAST(axi_rlast[12]),
        .AXI_12_RREADY(axi_rready[12]),
        .AXI_12_RRESP(axi_rresp[12]),
        .AXI_12_RVALID(axi_rvalid[12]),
        .AXI_12_WDATA(axi_wdata[12]),
        .AXI_12_WLAST(axi_wlast[12]),
        .AXI_12_WREADY(axi_wready[12]),
        .AXI_12_WSTRB(axi_wstrb[12]),
        .AXI_12_WVALID(axi_wvalid[12]),
        // port 13 signals
        .AXI_13_ACLK(clk),
        .AXI_13_ARESET_N(rst_n),
        .AXI_13_ARADDR(axi_araddr[13]),
        .AXI_13_ARBURST(axi_arburst[13]),
        .AXI_13_ARID(axi_arid[13]),
        .AXI_13_ARLEN(axi_arlen[13]),
        .AXI_13_ARREADY(axi_arready[13]),
        .AXI_13_ARSIZE(axi_arsize[13]),
        .AXI_13_ARVALID(axi_arvalid[13]),
        .AXI_13_AWADDR(axi_awaddr[13]),
        .AXI_13_AWBURST(axi_awburst[13]),
        .AXI_13_AWID(axi_awid[13]),
        .AXI_13_AWLEN(axi_awlen[13]),
        .AXI_13_AWREADY(axi_awready[13]),
        .AXI_13_AWSIZE(axi_awsize[13]),
        .AXI_13_AWVALID(axi_awvalid[13]),
        .AXI_13_BID(axi_bid[13]),
        .AXI_13_BREADY(axi_bready[13]),
        .AXI_13_BRESP(axi_bresp[13]),
        .AXI_13_BVALID(axi_bvalid[13]),
        .AXI_13_RDATA(axi_rdata[13]),
        .AXI_13_RID(axi_rid[13]),
        .AXI_13_RLAST(axi_rlast[13]),
        .AXI_13_RREADY(axi_rready[13]),
        .AXI_13_RRESP(axi_rresp[13]),
        .AXI_13_RVALID(axi_rvalid[13]),
        .AXI_13_WDATA(axi_wdata[13]),
        .AXI_13_WLAST(axi_wlast[13]),
        .AXI_13_WREADY(axi_wready[13]),
        .AXI_13_WSTRB(axi_wstrb[13]),
        .AXI_13_WVALID(axi_wvalid[13]),
        // port 14 signals
        .AXI_14_ACLK(clk),
        .AXI_14_ARESET_N(rst_n),
        .AXI_14_ARADDR(axi_araddr[14]),
        .AXI_14_ARBURST(axi_arburst[14]),
        .AXI_14_ARID(axi_arid[14]),
        .AXI_14_ARLEN(axi_arlen[14]),
        .AXI_14_ARREADY(axi_arready[14]),
        .AXI_14_ARSIZE(axi_arsize[14]),
        .AXI_14_ARVALID(axi_arvalid[14]),
        .AXI_14_AWADDR(axi_awaddr[14]),
        .AXI_14_AWBURST(axi_awburst[14]),
        .AXI_14_AWID(axi_awid[14]),
        .AXI_14_AWLEN(axi_awlen[13]),
        .AXI_14_AWREADY(axi_awready[14]),
        .AXI_14_AWSIZE(axi_awsize[14]),
        .AXI_14_AWVALID(axi_awvalid[14]),
        .AXI_14_BID(axi_bid[14]),
        .AXI_14_BREADY(axi_bready[14]),
        .AXI_14_BRESP(axi_bresp[14]),
        .AXI_14_BVALID(axi_bvalid[14]),
        .AXI_14_RDATA(axi_rdata[14]),
        .AXI_14_RID(axi_rid[14]),
        .AXI_14_RLAST(axi_rlast[14]),
        .AXI_14_RREADY(axi_rready[14]),
        .AXI_14_RRESP(axi_rresp[14]),
        .AXI_14_RVALID(axi_rvalid[14]),
        .AXI_14_WDATA(axi_wdata[14]),
        .AXI_14_WLAST(axi_wlast[14]),
        .AXI_14_WREADY(axi_wready[14]),
        .AXI_14_WSTRB(axi_wstrb[14]),
        .AXI_14_WVALID(axi_wvalid[14]),
        // port 15 signals
        .AXI_15_ACLK(clk),
        .AXI_15_ARESET_N(rst_n),
        .AXI_15_ARADDR(axi_araddr[15]),
        .AXI_15_ARBURST(axi_arburst[15]),
        .AXI_15_ARID(axi_arid[15]),
        .AXI_15_ARLEN(axi_arlen[15]),
        .AXI_15_ARREADY(axi_arready[15]),
        .AXI_15_ARSIZE(axi_arsize[15]),
        .AXI_15_ARVALID(axi_arvalid[15]),
        .AXI_15_AWADDR(axi_awaddr[15]),
        .AXI_15_AWBURST(axi_awburst[15]),
        .AXI_15_AWID(axi_awid[15]),
        .AXI_15_AWLEN(axi_awlen[15]),
        .AXI_15_AWREADY(axi_awready[15]),
        .AXI_15_AWSIZE(axi_awsize[15]),
        .AXI_15_AWVALID(axi_awvalid[15]),
        .AXI_15_BID(axi_bid[15]),
        .AXI_15_BREADY(axi_bready[15]),
        .AXI_15_BRESP(axi_bresp[15]),
        .AXI_15_BVALID(axi_bvalid[15]),
        .AXI_15_RDATA(axi_rdata[15]),
        .AXI_15_RID(axi_rid[15]),
        .AXI_15_RLAST(axi_rlast[15]),
        .AXI_15_RREADY(axi_rready[15]),
        .AXI_15_RRESP(axi_rresp[15]),
        .AXI_15_RVALID(axi_rvalid[15]),
        .AXI_15_WDATA(axi_wdata[15]),
        .AXI_15_WLAST(axi_wlast[15]),
        .AXI_15_WREADY(axi_wready[15]),
        .AXI_15_WSTRB(axi_wstrb[15]),
        .AXI_15_WVALID(axi_wvalid[15]),
        // APB port
        .APB_0_PCLK(APB_0_PCLK),
        .APB_0_PRESET_N(APB_0_PRESET_N),
        .APB_0_PWDATA(APB_0_PWDATA),
        .APB_0_PADDR(APB_0_PADDR),
        .APB_0_PENABLE(APB_0_PENABLE),
        .APB_0_PSEL(APB_0_PSEL),
        .APB_0_PWRITE(APB_0_PWRITE),
        .APB_0_PRDATA(APB_0_PRDATA),
        .APB_0_PREADY(APB_0_PREADY),
        .APB_0_PSLVERR(APB_0_PSLVERR),
        .apb_complete_0(apb_complete_0),
        // DRAM TEMPERATURE
        .DRAM_0_STAT_CATTRIP(DRAM_0_STAT_CATTRIP),
        .DRAM_0_STAT_TEMP(DRAM_0_STAT_TEMP)
    );

endmodule
