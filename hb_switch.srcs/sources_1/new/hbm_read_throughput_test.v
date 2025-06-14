`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 04/09/2025 03:04:20 PM
// Design Name: 
// Module Name: hbm_read_throughput_test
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


module hbm_read_throughput_test # (
    parameter BURST_LEN = 0,
    parameter GAP = 1,
    parameter REQ_NO = 1024
)(
    input i_clk,
    input i_rst_n,
    input i_HBM_REF_CLK_0,
    output reg done,
    output reg [31:0] total_lat
    );

    localparam ATOMIC_LEN = 32; // 32 bytes a time
    localparam GAP_BYTE = GAP * ATOMIC_LEN * (BURST_LEN + 1); // gap in bytes, address = address + GAP_BYTE
    localparam REQ_NO_WIDTH = 32;
    localparam LAT_WIDTH = 32;
    localparam ADDR_WIDTH = 28;
    localparam DATA_WIDTH = 256;
    localparam READ = 0;

    reg [ADDR_WIDTH-1:0] r_addr;
    reg [REQ_NO_WIDTH-1:0] r_reqs_done;
    reg [LAT_WIDTH-1:0] r_total_lat;

    wire r_req_rdy;
    reg r_req_en;
    wire r_valid;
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

    reg [REQ_NO_WIDTH-1:0] req_number;
    reg [1:0] state;
    localparam STOP = 2'b00;
    localparam READ_REQ = 2'b01;
    localparam READ_WAIT = 2'b10;

    always @(posedge i_clk) begin
        if (~i_rst_n) begin
            r_addr <= 0;
            r_req_en <= 0;
            state <= STOP;
            r_reqs_done <= 0;
            r_total_lat <= 0;
        end
        else begin
            case (STOP)
                STOP: begin
                    if (r_req_rdy && req_number < REQ_NO) begin
                        r_req_en <= 1;
                        req_number <= req_number + 1;
                        state <= READ_REQ;
                        r_total_lat <= r_total_lat + 1;
                    end
                    state <= STOP;
                end
                READ_REQ: begin
                    r_total_lat <= r_total_lat + 1;
                    if (r_valid && r_rlast) begin
                        r_reqs_done <= r_reqs_done + 1;
                    end
                    if (r_req_rdy) begin
                        if (req_number == REQ_NO) begin
                            r_req_en <= 0;
                            state <= READ_WAIT;
                        end
                        else begin
                            r_addr <= r_addr + GAP_BYTE;
                            r_req_en <= 1;
                            req_number <= req_number + 1;
                            state <= READ_REQ;
                        end
                    end
                    else begin
                        state <= READ_REQ;
                    end
                end
                READ_WAIT: begin
                    r_total_lat <= r_total_lat + 1;
                    if (r_valid && r_rlast) begin
                        r_reqs_done <= r_reqs_done + 1;
                    end
                    if (r_reqs_done == REQ_NO) begin
                        done <= 1;
                        total_lat <= r_total_lat;
                        state <= STOP;
                    end
                    else begin
                        state <= READ_WAIT;
                    end
                end
            endcase
        end
    end

endmodule
