`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 05/04/2025 04:22:49 PM
// Design Name: 
// Module Name: segmentation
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
    output reg [OUTPUT_DATA_WIDTH-1:0] data_out,
    output last_out, // whether it is the last ouput data
    output valid_out, // whether ouput data is valid
    input rdy_out // whether to output next segmentated data
    );
    
    // count for data output times
    reg [CNT_WIDTH-1:0] cnt;
    wire [CNT_WIDTH-1:0] start;

    // temporary storage of data
    reg [INPUT_DATA_WIDTH-1:0] input_data;

    reg [1:0] state;
    localparam DATA_INVALID = 2'b00;
    localparam DATA_VALID = 2'b01;
    localparam DATA_LAST = 2'b10;

    assign data_valid = (state == DATA_LAST) || (state == DATA_VALID);
    assign data_last = (state == DATA_LAST);

    reg running;

    // output logic
    assign last_out = data_last;
    assign rdy_in = running && (!data_valid || (data_last && rdy_out));
    assign valid_out = data_valid;
    assign start = (cnt == 0) ? N - 1 : cnt - 1;
    assign data_out = input_data[(start)*OUTPUT_DATA_WIDTH +: OUTPUT_DATA_WIDTH]; //system verilog specific

    assign d_cnt = cnt;

    // state machine
    always @(posedge clk) begin
        if (~rst_n) begin
            cnt <= #TCQ 0;
            running <= #TCQ 0;
            state <= #TCQ DATA_INVALID;
        end
        else begin
            running <= #TCQ 1;
            // if (valid_in) begin
            //     input_data <= #TCQ data_in;
            //     data_valid <= #TCQ 1;
            //     if (N > 1) begin
            //         cnt <= #TCQ cnt + 1;
            //     end
            // end
            // else begin
            //     if (last_data && rdy_out) begin
            //         data_valid <= #TCQ 0;
            //     end
            // end
            // if (valid_out && rdy_out && !last_data) begin
            //     if (N > 1) begin
            //         cnt <= #TCQ cnt + 1;
            //     end
            // end
            // if (cnt == N - 1 && rdy_out) begin
            //     if (N == 1 && valid_in != 1) begin
            //         last_data <= #TCQ 0;
            //     end
            //     else begin
            //         last_data <= #TCQ 1;
            //     end
            // end
            // else if (last_data && !rdy_out) begin
            //     last_data <= #TCQ 1;
            // end
            // else begin
            //     last_data <= #TCQ 0;
            // end
            case (state)
                DATA_INVALID: begin
                    if (valid_in) begin
                        input_data <= #TCQ data_in;
                        if (N == 1) begin
                            state <= #TCQ DATA_LAST;
                        end
                        else begin
                            state <= #TCQ DATA_VALID;
                            cnt <= #TCQ cnt + 1;
                        end
                    end 
                end
                DATA_VALID: begin
                    if (rdy_out) begin
                        cnt <= #TCQ cnt + 1;
                        if (cnt == N - 1) begin
                            state <= #TCQ DATA_LAST;
                        end
                    end
                end
                DATA_LAST: begin
                    if (rdy_out) begin
                        if (valid_in) begin
                            input_data <= #TCQ data_in;
                            if (N > 1) begin
                                cnt <= #TCQ cnt + 1;
                                state <= #TCQ DATA_VALID;
                            end
                        end
                        else begin
                            state <= #TCQ DATA_INVALID;
                        end
                    end
                end
                default: state <= #TCQ DATA_INVALID; 
            endcase
        end
    end
endmodule
