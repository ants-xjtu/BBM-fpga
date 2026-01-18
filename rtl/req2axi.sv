`timescale 1ns / 1ps

module req2axi #(
    parameter HBM_ADDR_WIDTH_PER_AXI_PORT = 23, // address per port, 28 bits = 256MB per port
    parameter REQ_TYPE_WIDTH = 1,
    parameter BURST_LENGTH = 4, // burst length (arlen/awlen), [0, 15]
    parameter BURST_SIZE = 5, // burst size (awsize/arsize), fixed 32 for HBM IP, i.e. 5 bits for 32
    parameter STACK_WIDTH = 1, // number of HBM stacks
    parameter AXI_PORT_WIDTH = 4, // number of HBM pesudo channels
    parameter ENGINE_ID = 0, // identify axi ports
    parameter STACK_ID = 0, // identify stack
    localparam AXI_ADDR_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + AXI_PORT_WIDTH + STACK_WIDTH + BURST_SIZE, // address used in AXI protocol
    localparam REQ_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + REQ_TYPE_WIDTH, // lower 5 bits of address is always 0, due to HBM burst size (32B)
    parameter TCQ = 1
)(
    // clock and reset
    input clk,
    input rst_n,
    // req in
    input [REQ_WIDTH-1:0] req_in,
    input [BURST_LENGTH-1:0] burst_length,
    input valid_in,
    output req_rdy,
    // AXI ports
    // write address channel
    output [AXI_ADDR_WIDTH-1:0] axi_awaddr,
    output axi_awvalid,
    output [5:0] axi_awid,
    input axi_awready,
    output [1:0] axi_awburst,
    output [2:0] axi_awsize,
    output [BURST_LENGTH-1:0] axi_awlen,
    // read address channel
    output [AXI_ADDR_WIDTH-1:0] axi_araddr,
    output axi_arvalid,
    output [5:0] axi_arid,
    input axi_arready,
    output [1:0] axi_arburst,
    output [2:0] axi_arsize,
    output [BURST_LENGTH-1:0] axi_arlen,
    // start signal
    output reg running // need reset
    );

    localparam READ = 1'b0;
    localparam WRITE = 1'b1;

    wire req_valid;
    wire [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] addr;
    wire req_type;
    wire [BURST_LENGTH-1:0] burst_len;

    reg [4:0] awid;
    
    wire [STACK_WIDTH-1:0] stack;
    wire [AXI_PORT_WIDTH-1:0] engine;
    assign stack = STACK_ID;
    assign engine = ENGINE_ID;

    wire is_read_req;
    wire is_write_req;

    assign is_read_req = (req_type == READ);
    assign is_write_req = (req_type == WRITE);

    wire prev_req_done;

    assign prev_req_done = axi_awvalid ? axi_awready : (axi_arvalid ? axi_arready : 1'b1);

    fwft_fifo #(
        .DATA_WIDTH(REQ_WIDTH + BURST_LENGTH),
        .DEPTH(2),
        .TYPE("distributed")
    ) req_skid_buffer_i (
        .clk(clk),
        .rst_n(rst_n),
        .wdata({req_in, burst_length}),
        .wdata_valid(valid_in),
        .wdata_rd(req_rdy),
        .rdata({addr, req_type, burst_len}),
        .rdata_valid(req_valid),
        .rdata_rd(prev_req_done)
    );

    // output logic
    assign axi_arid = 0; // always 0
    assign axi_awid = awid;
    assign axi_awburst = 2'b01; // incremental burst
    assign axi_arburst = 2'b01; // incremental burst
    assign axi_awsize = BURST_SIZE; // always 5
    assign axi_arsize = BURST_SIZE; // always 5

    assign axi_awlen = burst_len;
    assign axi_arlen = burst_len;

    assign axi_awaddr = {stack, engine, addr, {BURST_SIZE{1'b0}}};
    assign axi_araddr = {stack, engine, addr, {BURST_SIZE{1'b0}}}; 

    assign axi_awvalid = is_write_req && req_valid;
    assign axi_arvalid = is_read_req && req_valid;

    always @(posedge clk) begin
        if (~rst_n) begin
            awid <= #TCQ 0;
        end
        else begin
            if (axi_awvalid && axi_awready) begin
                awid <= #TCQ awid + 1;
            end
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            running <= #TCQ 0;
        end
        else begin
            running <= #TCQ 1;
        end
    end

endmodule
