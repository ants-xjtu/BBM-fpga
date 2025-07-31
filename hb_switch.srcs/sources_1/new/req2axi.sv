`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07/30/2025 11:16:24 AM
// Design Name: 
// Module Name: req2axi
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


module req2axi #(
    parameter ADDR_WIDTH = 28, // address per port, 28 bits = 256MB per port
    parameter CMD_WIDTH = 1,
    parameter BURST_LENGTH = 4, // burst length (arlen/awlen), [0, 15]
    parameter BURST_SIZE = 5, // burst size (awsize/arsize), fixed 32 for HBM IP, i.e. 5 bits for 32
    parameter STACK_WIDTH = 1, // number of HBM stacks
    parameter AXI_PORT_WIDTH = 4, // number of HBM pesudo channels
    parameter ENGINE_ID = 0, // identify axi ports
    parameter STACK_ID = 0, // identify stack
    localparam AXI_ADDR_WIDTH = ADDR_WIDTH + AXI_PORT_WIDTH + STACK_WIDTH, // address used in AXI protocol
    localparam REQ_WIDTH = ADDR_WIDTH - BURST_SIZE + CMD_WIDTH + BURST_LENGTH, // lower 5 bits of address is always 0, due to HBM burst size (32B)
    parameter TCQ = 1
)(
    // clock and reset
    input clk,
    input rst_n,
    // req in
    input [REQ_WIDTH-1:0] req_in,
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
    output [BURST_LENGTH-1:0] axi_arlen
    );

    localparam READ = 1'b0;
    localparam WRITE = 1'b1;

    reg [REQ_WIDTH-1:0] input_req;
    reg req_valid;
    reg [4:0] awid;
    reg awvalid;
    reg arvalid;
    reg next_req_rdy;
    reg [STACK_WIDTH-1:0] stack = STACK_ID;
    reg [AXI_PORT_WIDTH-1:0] engine = ENGINE_ID;

    wire [BURST_LENGTH-1:0] burst_len = input_req[BURST_LENGTH-1:0];
    wire req_type = input_req[BURST_LENGTH];
    wire [ADDR_WIDTH-BURST_SIZE-1:0] addr = input_req[REQ_WIDTH-1:BURST_LENGTH+1]; 
    wire is_read_req = (req_type == READ);
    wire is_write_req = (req_type == WRITE);

    // output logic
    assign axi_arid = 0;
    assign axi_awid = awid;
    assign axi_awburst = 2'b01; // incremental burst
    assign axi_arburst = 2'b01; // incremental burst
    assign axi_awsize = BURST_SIZE;
    assign axi_arsize = BURST_SIZE;

    assign axi_awlen = burst_len;
    assign axi_arlen = burst_len;

    assign axi_awaddr = {STACK_ID, ENGINE_ID, addr, {BURST_SIZE{1'b0}}};
    assign axi_araddr = {STACK_ID, ENGINE_ID, addr, {BURST_SIZE{1'b0}}}; 

    assign axi_awvalid = is_write_req && req_valid;
    assign axi_arvalid = is_read_req && req_valid;

    wire prev_req_done = axi_awvalid ? axi_awready : (axi_arvalid ? axi_arready : 1'b1);
    assign req_rdy = next_req_rdy && prev_req_done;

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
            arvalid <= #TCQ 0;
            awvalid <= #TCQ 0;
            next_req_rdy <= #TCQ 0;
            req_valid <= #TCQ 0;
            input_req <= #TCQ 0;
        end
        else begin
            next_req_rdy <= #TCQ 1;
            if (prev_req_done && valid_in) begin
                input_req <= #TCQ req_in;
                req_valid <= #TCQ 1;
            end
            else begin
                if (prev_req_done) begin
                    req_valid <= #TCQ 0;
                end
            end
        end
    end
endmodule
