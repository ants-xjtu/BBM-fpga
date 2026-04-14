`timescale 1ns / 1ps

module segmentation #(
    parameter N = 4,
    parameter INPUT_DATA_WIDTH = 32,
    parameter OUTPUT_DATA_WIDTH = INPUT_DATA_WIDTH / N,
    parameter TCQ = 1,
    localparam CNT_WIDTH = (N == 1) ? 1: $clog2(N)
)(
    // debug ports
    output [CNT_WIDTH-1:0] d_cnt,
    // clock and reset
    input clk,
    input rst_n,
    // data input
    input [INPUT_DATA_WIDTH-1:0] data_in, 
    input valid_in, // whether input data is valid
    output rdy_in,  // whether upper level can send next data
    // data output
    output [OUTPUT_DATA_WIDTH-1:0] data_out,
    output last_out, // whether it is the last ouput data
    output valid_out, // whether ouput data is valid
    input rdy_out, // whether to output next segmentated data
    // start signal
    output reg running // need reset
    );

    // internal reg
    // need reset
    reg [CNT_WIDTH-1:0] cnt;

    wire [INPUT_DATA_WIDTH-1:0] fifo_rdata;
    wire fifo_rdata_valid;
    wire fifo_rdata_rd;
    wire fifo_wdata_rd;
    wire fire_out;
    wire data_last;

    assign fire_out = valid_out && rdy_out;
    assign data_last = (cnt == N - 1);

    fwft_fifo #(
        .DATA_WIDTH(INPUT_DATA_WIDTH),
        .DEPTH(2),
        .TYPE("distributed"),
        .TCQ(TCQ)
    ) data_skid_buffer_i (
        .clk(clk),
        .rst_n(rst_n),
        .wdata(data_in),
        .wdata_valid(valid_in),
        .wdata_rd(fifo_wdata_rd),
        .rdata(fifo_rdata),
        .rdata_valid(fifo_rdata_valid),
        .rdata_rd(fifo_rdata_rd),
        .current_depth()
    );

    // output logic
    assign last_out = fifo_rdata_valid && data_last;
    assign rdy_in = fifo_wdata_rd;
    assign valid_out = fifo_rdata_valid;
    assign fifo_rdata_rd = fire_out && data_last;
    assign data_out = fifo_rdata[cnt*OUTPUT_DATA_WIDTH +: OUTPUT_DATA_WIDTH];

    assign d_cnt = cnt;

    always @(posedge clk) begin
        if (~rst_n) begin
            cnt <= #TCQ 0;
        end
        else begin
            if (fire_out) begin
                if (data_last) begin
                    cnt <= #TCQ 0;
                end
                else begin
                    cnt <= #TCQ cnt + 1;
                end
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
