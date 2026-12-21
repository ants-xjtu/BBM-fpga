`timescale 1ns / 1ps

module integration #(
    parameter N = 4,
    parameter INPUT_DATA_WIDTH = 8,
    parameter OUTPUT_DATA_WIDTH = INPUT_DATA_WIDTH * N,
    parameter TCQ = 1,
    localparam CNT_WIDTH = (N == 1) ? 1 : $clog2(N)
)(
    // debug ports
    output [CNT_WIDTH-1:0] d_cnt,
    // clock and reset
    input clk,
    input rst_n,
    // data input
    input [INPUT_DATA_WIDTH-1:0] data_in,
    input valid_in,
    input last_in,
    output rdy_in,
    // data output
    output [OUTPUT_DATA_WIDTH-1:0] data_out,
    output valid_out,
    input rdy_out,
    // start signal
    output reg running // need reset
    );

    // internal reg
    reg [CNT_WIDTH-1:0] cnt;
    reg [OUTPUT_DATA_WIDTH-1:0] output_data = 0;
    reg output_valid;

    wire [INPUT_DATA_WIDTH:0] fifo_rdata;
    wire fifo_rdata_valid;
    wire fifo_rdata_rd;
    wire fifo_wdata_rd;
    wire fifo_last;
    wire [INPUT_DATA_WIDTH-1:0] fifo_data;
    wire output_fire;
    wire fifo_fire;

    assign fifo_last = fifo_rdata[INPUT_DATA_WIDTH];
    assign fifo_data = fifo_rdata[INPUT_DATA_WIDTH-1:0];
    assign output_fire = valid_out && rdy_out;
    assign fifo_fire = fifo_rdata_valid && (~output_valid || output_fire);

    fwft_fifo #(
        .DATA_WIDTH(INPUT_DATA_WIDTH + 1),
        .DEPTH(2),
        .TYPE("distributed"),
        .TCQ(TCQ)
    ) data_skid_buffer_i (
        .clk(clk),
        .rst_n(rst_n),
        .wdata({last_in, data_in}),
        .wdata_valid(valid_in),
        .wdata_rd(fifo_wdata_rd),
        .rdata(fifo_rdata),
        .rdata_valid(fifo_rdata_valid),
        .rdata_rd(fifo_rdata_rd),
        .current_depth()
    );

    // output logic
    assign rdy_in = fifo_wdata_rd;
    assign data_out = output_data;
    assign valid_out = output_valid;
    assign fifo_rdata_rd = fifo_fire;
    assign d_cnt = cnt;

    always @(posedge clk) begin
        if (fifo_fire) begin
            output_data[cnt*INPUT_DATA_WIDTH +: INPUT_DATA_WIDTH] <= #TCQ fifo_data;
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            cnt <= #TCQ 0;
            output_valid <= #TCQ 0;
        end
        else begin
            if (fifo_fire) begin
                if ((N == 1) || fifo_last) begin
                    output_valid <= #TCQ 1'b1;
                    cnt <= #TCQ 0;
                end
                else begin
                    output_valid <= #TCQ 1'b0;
                    cnt <= #TCQ cnt + 1'b1;
                end
            end
            else if (output_fire) begin
                output_valid <= #TCQ 1'b0;
                cnt <= #TCQ 0;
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
