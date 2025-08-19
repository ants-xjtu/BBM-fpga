`timescale 1ns / 1ps

module hbm_traffic_generator #(
    parameter string ACCESS_TYPE = "LINEAR",
    parameter BATCH_SIZE = 16, // in txn num
    parameter STRIDE = 0, // in txn num
    parameter TXN_DATA_WIDTH = 2048,
    parameter ADDR_WIDTH_PER_AXI_PORT = 23,
    parameter REQ_TYPE_WIDTH = 1,
    parameter BURST_LENGTH = 4,
    localparam REQ_WIDTH = ADDR_WIDTH_PER_AXI_PORT + REQ_TYPE_WIDTH + BURST_LENGTH
) (
    // clock and reset
    input clk,
    input rst_n,
    // start
    input start_traffic,
    // output
    output [REQ_WIDTH-1:0] req,
    output reg req_valid,
    input req_rdy,
    output [TXN_DATA_WIDTH-1:0] wdata,
    output reg wdata_valid,
    input wdata_rdy,
    input [TXN_DATA_WIDTH-1:0] rdata,
    input rdata_valid,
    output reg rdata_rdy,
    // debug
    output d_addr,
    output d_req_type,
    output d_burst_len
);
    
    localparam READ = 1'b0;
    localparam WRITE = 1'b1;

    localparam HBM_DATA_WIDTH = 256;
    localparam TXN_SIZE = TXN_DATA_WIDTH / HBM_DATA_WIDTH;

    wire [BURST_LENGTH-1:0] burst_len;
    assign burst_len = TXN_SIZE - 1;

    reg [ADDR_WIDTH_PER_AXI_PORT-1:0] addr = 0;
    reg [4:0] cnt = 0;

    assign req = {addr, READ, burst_len};
    assign wdata = 0;

    assign d_addr = addr;
    assign d_req_type = READ;
    assign d_burst_len = burst_len;

    always @(posedge clk) begin
        if (~rst_n) begin
            req_valid <= 0;
            wdata_valid <= 0;
            rdata_rdy <= 0;
        end
        else begin
            if (start_traffic) begin
                req_valid <= 1;
                rdata_rdy <= 1;
            end
        end
    end

    always @(posedge clk) begin
        if (req_valid && req_rdy) begin
            cnt <= cnt + 1;
            addr <= addr + TXN_SIZE;
            if (cnt == BATCH_SIZE - 1) begin
                cnt <= 0;
                addr <= addr + (STRIDE + 1) * (TXN_SIZE);
            end
        end
    end

endmodule