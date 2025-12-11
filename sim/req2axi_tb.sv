`timescale 1ns / 1ps

module req2axi_tb(

    );

    parameter HBM_ADDR_WIDTH_PER_AXI_PORT = 23;
    parameter REQ_TYPE_WIDTH = 1;
    parameter BURST_LENGTH = 4; 
    parameter BURST_SIZE = 5;
    parameter STACK_WIDTH = 1;
    parameter AXI_PORT_WIDTH = 4;
    parameter ENGINE_ID = 0;
    parameter STACK_ID = 0; 
    localparam AXI_ADDR_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + AXI_PORT_WIDTH + STACK_WIDTH + BURST_SIZE; 
    localparam REQ_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + REQ_TYPE_WIDTH; 

    localparam READ = 0;
    localparam WRITE = 1;

    // clock and reset
    reg clk;
    reg rst_n;
    // req in
    wire [REQ_WIDTH-1:0] req;
    reg [BURST_LENGTH-1:0] burst_len;
    reg valid_in;
    wire req_rdy;
    // write address channel
    wire [AXI_ADDR_WIDTH-1:0] axi_awaddr;
    wire axi_awvalid;
    reg axi_awready;
    wire [5:0] axi_awid;
    wire [1:0] axi_awburst;
    wire [2:0] axi_awsize;
    wire [BURST_LENGTH-1:0] axi_awlen;
    // read address channel
    wire [AXI_ADDR_WIDTH-1:0] axi_araddr;
    wire axi_arvalid;
    reg axi_arready;
    wire [5:0] axi_arid;
    wire [1:0] axi_arburst;
    wire [2:0] axi_arsize;
    wire [BURST_LENGTH-1:0] axi_arlen;
    // start signal
    wire running;

    reg [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] addr;
    reg req_type;

    wire [HBM_ADDR_WIDTH_PER_AXI_PORT+BURST_SIZE-1:0] addr_out;
    wire [AXI_PORT_WIDTH-1:0] port_out;
    wire [STACK_WIDTH-1:0] stack_out;

    assign req = {addr, req_type};

    assign {stack_out, port_out, addr_out} = (axi_awvalid) ? axi_awaddr : axi_araddr;

    req2axi #(
        .HBM_ADDR_WIDTH_PER_AXI_PORT(HBM_ADDR_WIDTH_PER_AXI_PORT),
        .REQ_TYPE_WIDTH(REQ_TYPE_WIDTH),
        .BURST_LENGTH(BURST_LENGTH),
        .BURST_SIZE(BURST_SIZE),
        .STACK_WIDTH(STACK_WIDTH),
        .AXI_PORT_WIDTH(AXI_PORT_WIDTH),
        .ENGINE_ID(ENGINE_ID),
        .STACK_ID(STACK_ID)
    ) UUT (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // req in
        .req_in(req),
        .burst_length(burst_len),
        .valid_in(valid_in),
        .req_rdy(req_rdy),
        // axi ports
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
        // start signal
        .running(running)
    );

    always begin
        clk = 1'b1;
        #5;
        clk = 1'b0;
        #5;
    end

    initial begin
        $dumpfile("req2axi_tb.vcd");
        $dumpvars(0, req2axi_tb);
    end

    initial begin
        rst_n = 0;
    
        #11;
        rst_n = 1;

        #20;
        axi_awready = 1;
        axi_arready = 1;
        
        // one read
        #10;
        valid_in = 1;
        addr = 23'haaaaaaaa;
        req_type = READ;
        burst_len = 0;

        #10;
        valid_in = 0;

        // one read
        #10;
        valid_in = 1;
        addr = addr + 1;
        req_type = READ;
        burst_len = 2;

        #10;
        valid_in = 0;

        // one write
        #10;
        valid_in = 1;
        addr = addr + 1;
        req_type = WRITE;
        burst_len = 4;

        #10;
        valid_in = 0;

        // one write
        #10;
        valid_in = 1;
        addr = addr + 1;
        req_type = WRITE;
        burst_len = 3;

        #10;
        valid_in = 0;

        // one read
        #10;
        valid_in = 1;
        addr = addr + 1;
        req_type = READ;
        burst_len = 4;

        #10;
        valid_in = 0;

        // consecutive read and write
        #10;
        valid_in = 1;
        addr = addr + 1;
        req_type = READ;
        burst_len = 2;
        #10;
        addr = addr + 1;
        req_type = READ;
        burst_len = 4;
        #10;
        addr = addr + 1;
        req_type = WRITE;
        burst_len = 8;
        #10;
        addr = addr + 1;
        req_type = WRITE;
        burst_len = 8;
        #10;
        valid_in = 1;
        addr = addr + 1;
        req_type = READ;
        burst_len = 3;

        #10;
        valid_in = 0;

        // read/write more than one cycle
        #10;
        valid_in = 1;
        addr = addr + 1;
        req_type = READ;
        burst_len = 2;
        #10;
        addr = addr + 1;
        req_type = READ;
        burst_len = 1;
        #10;
        addr = addr + 1;
        req_type = WRITE;
        burst_len = 3;
        axi_arready = 0;
        #10;
        axi_arready = 1;
        #10;
        axi_arready = 0;
        axi_awready = 0;
        addr = addr + 1;
        req_type = WRITE;
        burst_len = 2;
        #30;
        axi_awready = 1;
        #10;
        axi_awready = 0;
        addr = addr + 1;
        req_type = READ;
        burst_len = 3;
        #10;
        axi_awready = 1;
        #10;
        valid_in = 0;
        #10;
        axi_arready = 1;
        
        #1000;
        $finish;
    end
endmodule
