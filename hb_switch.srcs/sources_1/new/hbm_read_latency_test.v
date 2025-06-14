`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 04/05/2025 04:15:41 PM
// Design Name: 
// Module Name: hbm_read_latency_test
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


module hbm_read_latency_test # (
    parameter BURST_LEN = 0, // O for no burst mode
    parameter GAP = 1, // gap of each address, measured in txn unit
    parameter REQ_NO = 1024,
    parameter REQ_NO_WIDTH = 32,
    parameter LAT_WIDTH = 16
)(
    input i_clk,
    input i_HBM_REF_CLK_0,
    input i_rst_n,
    output reg done,
    output reg [LAT_WIDTH-1:0] latency
);
    localparam ATOMIC_LEN = 32; // 32 bytes a time
    localparam GAP_BYTE = GAP * ATOMIC_LEN * (BURST_LEN + 1); // gap in bytes, address = address + GAP_BYTE
    localparam ADDR_WIDTH = 28;
    localparam DATA_WIDTH = 256;
    localparam READ = 0;

    reg [LAT_WIDTH-1:0] req_lats [0:REQ_NO-1];

    reg [ADDR_WIDTH-1:0]  r_addr;
    reg [LAT_WIDTH-1:0] r_lat;

    wire r_req_rdy;
    reg r_req_en;
    wire r_rvalid;
    wire r_rlast;
    wire [DATA_WIDTH-1:0] r_rdata;
    wire [3:0] r_burst_len = BURST_LEN;

    hbm_interface # (
        .ADDR_WIDTH(ADDR_WIDTH),
        .DATA_WIDTH(DATA_WIDTH)
    ) hbm_infc (
        .clk(i_clk),
        .rst_n(i_rst_n),
        .HBM_REF_CLK_0(i_HBM_REF_CLK_0),
        .req_en_00(r_req_en),
        .req_rdy_00(r_req_rdy),
        .addr_00(r_addr),
        .burst_len_00(r_burst_len),
        .cmd_00(READ),
        .rvalid_00(r_rvalid),
        .rlast_00(r_rlast),
        .rdata_00(r_rdata)
    );

    reg [1:0] state;
    reg [31:0] req_number;
    localparam STOP = 2'b00;
    localparam READ_REQ = 2'b01;
    localparam READ_WAIT = 2'b10;

    always @(posedge i_clk) begin
        if (~i_clk) begin
            r_addr <= 0;
            r_lat <= 0;
            req_number <= 0;
            r_req_en <= 0;
            state <= STOP;
            done <= 0;
            latency <= 0;
        end
        else begin
            case (state)
                STOP: begin
                    done <= 0;
                    latency <= 0;
                    if (r_req_rdy == 1 && req_number < REQ_NO) begin
                        r_lat <= r_lat + 1;
                        state <= READ_REQ;
                        r_req_en <= 1;
                    end
                    else begin
                        state <= STOP;
                    end
                end
                READ_REQ: begin
                    done <= 0;
                    latency <= 0;
                    r_lat <= r_lat + 1;
                    if (r_req_rdy == 1) begin
                        r_req_en <= 0;
                        state <= READ_WAIT;
                    end
                    else begin
                        state <= READ_REQ;
                    end
                end
                READ_WAIT: begin
                    if (r_rvalid && r_rlast) begin
                        state <= STOP;
                        r_lat <= 0;
                        r_addr <= r_addr + GAP_BYTE;
                        req_number <= req_number + 1;
                        req_lats[req_number] <= r_lat + 1;
                        done <= 1;
                        latency <= r_lat + 1;
                    end
                    else begin
                        r_lat <= r_lat + 1;
                        done <= 0;
                        latency <= 0;
                    end
                end
            endcase
        end
    end
endmodule