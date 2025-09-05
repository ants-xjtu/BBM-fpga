`timescale 1ns / 1ps

module hbm_traffic_generator #(
    parameter string ACCESS_TYPE = "LINEAR",
    parameter BATCH_SIZE = 16, // in txn num
    parameter STRIDE = 0, // in txn num
    parameter TXN_DATA_WIDTH = 2048,
    parameter HBM_ADDR_WIDTH_PER_AXI_PORT = 23,
    parameter REQ_TYPE_WIDTH = 1,
    parameter BURST_LENGTH = 4,
    parameter PRBS_WIDTH = 23,
    parameter POLY_TAP0 = 18,
    parameter POLY_TAP1 = 23,
    localparam REQ_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + REQ_TYPE_WIDTH + BURST_LENGTH
) (
    // clock and reset
    input clk,
    input rst_n,
    // start
    input start_traffic,
    input stop_traffic,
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
    // PRBS
    input [PRBS_WIDTH-1:0] prbs_seed,
    // debug
    output [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] d_addr,
    output d_req_type,
    output [BURST_LENGTH-1:0] d_burst_len
);
    
    localparam READ = 1'b0;
    localparam WRITE = 1'b1;

    localparam HBM_DATA_WIDTH = 256;
    localparam TXN_SIZE = TXN_DATA_WIDTH / HBM_DATA_WIDTH;

    localparam BIT_MASK = $clog2(BATCH_SIZE * TXN_SIZE);

    wire [BURST_LENGTH-1:0] burst_len;
    assign burst_len = TXN_SIZE - 1;

    reg [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] start_addr = 0;
    reg [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] addr = 0;
    reg [4:0] cnt = 0;

    reg prbs_load_seed = 0;
    reg prbs_en = 0;
    wire [PRBS_WIDTH-1:0] prbs_out;

    assign req = {addr, READ, burst_len};
    assign wdata = 0;

    assign d_addr = addr;
    assign d_req_type = READ;
    assign d_burst_len = burst_len;

    assign rdata_rdy = 1;

    always @(posedge clk) begin
        if (~rst_n) begin
            req_valid <= 0;
            wdata_valid <= 0;
            rdata_rdy <= 0;
            prbs_load_seed <= 1;
        end
        else begin
            prbs_load_seed <= 0;
            if (start_traffic) begin
                req_valid <= 1;
            end
            else if (stop_traffic) begin
                req_valid <= 0;
            end
        end
    end

    generate
        if (ACCESS_TYPE == "RANDOM") begin
            prbs #(
                .PRBS_WIDTH(PRBS_WIDTH),
                .POLY_TAP0(POLY_TAP0),
                .POLY_TAP1(POLY_TAP1)
            ) prbs_i (
                .clk(clk),
                .rst_n(rst_n),
                .prbs_seed(prbs_seed),
                .prbs_load_seed(prbs_load_seed),
                .prbs_en(prbs_en),
                .prbs_out(prbs_out)
            );
        end
    endgenerate

    always @(posedge clk) begin
        prbs_en <= 0;
        if (req_valid && req_rdy) begin
            cnt <= cnt + 1;
            addr <= addr + TXN_SIZE;
            if (cnt == BATCH_SIZE - 1) begin
                cnt <= 0;
                if (ACCESS_TYPE == "LINEAR") begin
                    addr <= start_addr + (STRIDE + 1) * (BATCH_SIZE * TXN_SIZE);
                    start_addr <= start_addr + (STRIDE + 1) * (BATCH_SIZE * TXN_SIZE);
                end
                else begin
                    prbs_en <= 1;
                    addr <= {prbs_out[PRBS_WIDTH-1:BIT_MASK], {BIT_MASK{1'b0}}};
                end
            end
        end
    end
    
endmodule