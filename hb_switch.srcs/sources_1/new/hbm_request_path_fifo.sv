`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 05/08/2025 03:23:28 PM
// Design Name: 
// Module Name: hbm_request_path_fifo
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


module hbm_request_path_fifo #(
    parameter N = 4,
    parameter REQ_WIDTH
)(
    // clock and reset
    input clk,
    input rst_n,
    // read req in
    input [REQ_WIDTH-1:0] rreq_in,
    input rreq_valid,
    output rreq_rdy,
    // write req in
    input [REQ_WIDTH-1:0] wreq_in,
    input wreq_valid,
    output wreq_rdy,
    // req out
    // port 0
    output [REQ_WIDTH-1:0] req_out_00,
    output valid_out_00,
    input rdy_out_00,
    // port 1
    output [REQ_WIDTH-1:0] req_out_01,
    output valid_out_01,
    input rdy_out_01,
    // port 2
    output [REQ_WIDTH-1:0] req_out_02,
    output valid_out_02,
    input rdy_out_02,
    // port 3
    output [REQ_WIDTH-1:0] req_out_03,
    output valid_out_03,
    input rdy_out_03,
    // port 4
    output [REQ_WIDTH-1:0] req_out_04,
    output valid_out_04,
    input rdy_out_04,
    // port 5   
    output [REQ_WIDTH-1:0] req_out_05,
    output valid_out_05,
    input rdy_out_05,
    // port 6
    output [REQ_WIDTH-1:0] req_out_06,
    output valid_out_06,
    input rdy_out_06,
    // port 7
    output [REQ_WIDTH-1:0] req_out_07,
    output valid_out_07,
    input rdy_out_07,
    // port 8
    output [REQ_WIDTH-1:0] req_out_08,
    output valid_out_08,
    input rdy_out_08,
    // port 9
    output [REQ_WIDTH-1:0] req_out_09,
    output valid_out_09,
    input rdy_out_09,
    // port 10
    output [REQ_WIDTH-1:0] req_out_10,
    output valid_out_10,
    input rdy_out_10,
    // port 11
    output [REQ_WIDTH-1:0] req_out_11,
    output valid_out_11,
    input rdy_out_11,
    // port 12
    output [REQ_WIDTH-1:0] req_out_12,
    output valid_out_12,
    input rdy_out_12,
    // port 13
    output [REQ_WIDTH-1:0] req_out_13,
    output valid_out_13,
    input rdy_out_13,
    // port 14
    output [REQ_WIDTH-1:0] req_out_14,
    output valid_out_14,
    input rdy_out_14,
    // port 15
    output [REQ_WIDTH-1:0] req_out_15,
    output valid_out_15,
    input rdy_out_15
    );

    wire w_full;
    wire r_full;
    wire w_rd_en;
    wire r_rd_en;
    wire w_empty;
    wire r_empty;
    wire [REQ_WIDTH-1:0] wreq_out;
    wire [REQ_WIDTH-1:0] rreq_out;

    wire [REQ_WIDTH-1:0] req_sched;
    wire sched_valid;
    wire sched_rdy;

    assign wreq_rdy = ~w_full;
    assign rreq_edy = ~r_full;

    req_queue_t wreq_queue (
        .clk(clk),
        .srst(~rst_n),
        .dout(wreq_out),
        .rd_en(w_rd_en && ~w_empty),
        .empty(w_empty),
        .din(wreq_in),
        .wr_en(wreq_valid && ~full),
        .full(w_full)
    );

    req_queue_t rreq_queue (
        .clk(clk),
        .srst(~rst_n),
        .dout(rreq_out),
        .rd_en(r_rd_en && ~r_empty),
        .empty(r_empty),
        .din(rreq_in),
        .wr_en(rreq_valid && ~full),
        .full(r_full)
    );

    sch_read_first # (
        .DATA_WIDTH(REQ_WIDTH)
    ) scheduler (
        .clk(clk),
        .rst_n(rst_n),
        .rqueue_data(rreq_out),
        .r_valid(~r_empty),
        .r_rd_en(r_rd_en),
        .wqueue_data(wreq_out),
        .w_valid(~w_empty),
        .w_rd_en(w_rd_en),
        .data_out(req_sched),
        .valid_out(valid_sched),
        .rdy_in(rdy_sched)
    );

    wire [15:0][REQ_WIDTH-1:0] req_out;
    wire [15:0] valid_out;
    wire [15:0] rdy_out;

    wire [N:0] rdy_out_chain;
    assign rdy_out_chain[0] = 1'b1;

    genvar i;
    generate
        for (i = 0; i < N; i = i + 1) begin
            assign req_out[i] = req_sched;
            assign valid_out[i] = valid_sched;
        end
    endgenerate

    generate
        for (i = 0; i < N; i = i + 1) begin
            assign rdy_out_chain[i+1] = rdy_out_chain[i] && rdy_out[i];
        end
    endgenerate

    assign req_out_00 = req_out[0];
    assign req_out_01 = req_out[1];
    assign req_out_02 = req_out[2];
    assign req_out_03 = req_out[3];
    assign req_out_04 = req_out[4];
    assign req_out_05 = req_out[5];
    assign req_out_06 = req_out[6];
    assign req_out_07 = req_out[7];
    assign req_out_08 = req_out[8];
    assign req_out_09 = req_out[9];
    assign req_out_10 = req_out[10];
    assign req_out_11 = req_out[11];
    assign req_out_12 = req_out[12];
    assign req_out_13 = req_out[13];
    assign req_out_14 = req_out[14];
    assign req_out_15 = req_out[15];

    assign valid_out_00 = valid_out[0];
    assign valid_out_01 = valid_out[1];
    assign valid_out_02 = valid_out[2];
    assign valid_out_03 = valid_out[3];
    assign valid_out_04 = valid_out[4];
    assign valid_out_05 = valid_out[5];
    assign valid_out_06 = valid_out[6];
    assign valid_out_07 = valid_out[7];
    assign valid_out_08 = valid_out[8];
    assign valid_out_09 = valid_out[9];
    assign valid_out_10 = valid_out[10];
    assign valid_out_11 = valid_out[11];
    assign valid_out_12 = valid_out[12];
    assign valid_out_13 = valid_out[13];
    assign valid_out_14 = valid_out[14];
    assign valid_out_15 = valid_out[15];

    assign rdy_out[0] = rdy_out_00;
    assign rdy_out[1] = rdy_out_01;
    assign rdy_out[2] = rdy_out_02;
    assign rdy_out[3] = rdy_out_03;
    assign rdy_out[4] = rdy_out_04;
    assign rdy_out[5] = rdy_out_05;
    assign rdy_out[6] = rdy_out_06;
    assign rdy_out[7] = rdy_out_07;
    assign rdy_out[8] = rdy_out_08;
    assign rdy_out[9] = rdy_out_09;
    assign rdy_out[10] = rdy_out_10;
    assign rdy_out[11] = rdy_out_11;
    assign rdy_out[12] = rdy_out_12;
    assign rdy_out[13] = rdy_out_13;
    assign rdy_out[14] = rdy_out_14;
    assign rdy_out[15] = rdy_out_15;

endmodule
