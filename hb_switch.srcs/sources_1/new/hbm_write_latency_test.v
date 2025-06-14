`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 04/05/2025 04:15:41 PM
// Design Name: 
// Module Name: hbm_write_latency_test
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


module hbm_write_latency_test # (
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
    localparam WRITE = 1;

    reg [LAT_WIDTH-1:0] req_lats [0:REQ_NO-1];

    reg [ADDR_WIDTH-1:0]  w_addr;
    reg [LAT_WIDTH-1:0] w_lat;

    wire w_req_rdy;
    reg w_req_en;
    wire w_data_rdy;
    reg w_data_en;
    reg w_wlast;
    wire [DATA_WIDTH/8-1:0] w_wstrb = {(DATA_WIDTH/8){1'b1}};
    wire [DATA_WIDTH-1:0] w_wdata = {(DATA_WIDTH/2){2'b01}};
    wire [3:0] w_burst_len = BURST_LEN;
    wire w_bvalid;
    wire w_bid;

    hbm_interface # (
        .ADDR_WIDTH(ADDR_WIDTH),
        .DATA_WIDTH(DATA_WIDTH)
    ) hbm_infc (
        .clk(i_clk),
        .rst_n(i_rst_n),
        .HBM_REF_CLK_0(i_HBM_REF_CLK_0),
        .req_en_00(w_req_en),
        .req_rdy_00(w_req_rdy),
        .addr_00(w_addr),
        .burst_len_00(w_burst_len),
        .cmd_00(WRITE),
        .wdata_en_00(w_data_en),
        .wdata_rdy_00(w_data_rdy),
        .wdata_00(w_wdata),
        .wmask_00(w_wstrb),
        .wlast_00(w_wlast),
        .bvalid_00(w_bvalid),
        .bid_00(w_bid)
    );

    reg [1:0] state;
    reg [31:0] req_number;
    reg [3:0] dcnt; // burst len 
    localparam STOP = 2'b00;
    localparam WRITE_REQ = 2'b01;
    localparam WRITE_WAIT = 2'b10;

    always @(posedge i_clk) begin
        if (~i_clk) begin
            w_addr <= 0;
            w_lat <= 0;
            req_number <= 0;
            w_req_en <= 0;
            w_data_en <= 0;
            w_wlast <= 0;
            dcnt <= 0;
            state <= STOP;
            done <= 0;
            latency <= 0;
        end
        else begin
            case (state)
                STOP: begin
                    done <= 0;
                    latency <= 0;
                    if (w_req_rdy == 1 && req_number < REQ_NO) begin
                        w_lat <= w_lat + 1;
                        state <= WRITE_REQ;
                        w_req_en <= 1;
                        if (w_data_rdy == 1) begin
                            w_data_en <= 1;
                            if (dcnt == w_burst_len) begin
                                w_wlast <= 1;
                            end 
                            else begin
                                dcnt <= dcnt + 1;
                            end
                        end
                    end
                    else begin
                        state <= STOP;
                    end
                end
                WRITE_REQ: begin
                    done <= 0;
                    latency <= 0;
                    if (w_req_rdy == 1) begin
                        w_req_en <= 0;
                    end
                    if (w_data_rdy == 1) begin
                        if (w_wlast) begin
                            w_data_en <= 0;
                            dcnt <= 0;
                        end
                        else if (dcnt < w_burst_len) begin
                            w_data_en <= 1;
                            dcnt <= dcnt + 1;
                        end
                        else begin
                            w_data_en <= 1;
                            w_wlast <= 1;
                        end
                    end
                    if (w_data_rdy == 1 && w_req_rdy == 1 && w_wlast == 1) begin
                        w_wlast <= 0;
                        state <= WRITE_WAIT;
                    end
                end     
                WRITE_WAIT: begin
                    if (w_bvalid) begin
                        state <= STOP;
                        w_lat <= 0;
                        w_addr <= w_addr + GAP_BYTE;
                        req_number <= req_number + 1;
                        req_lats[req_number] <= w_lat + 1;
                        done <= 1;
                        latency <= w_lat + 1;
                    end
                    else begin
                        w_lat <= w_lat + 1;
                        done <= 0;
                        latency <= 0;
                    end
                end
            endcase
        end
    end
endmodule
