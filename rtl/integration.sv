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

    localparam DATA_INVALID = 2'b00;
    localparam DATA_PREPARED = 2'b01;
    localparam DATA_VALID = 2'b10;

    // internal reg
    // need reset
    reg [CNT_WIDTH-1:0] cnt;
    reg [1:0] state;
    // do not need reset
    // temperorily store output data
    reg [OUTPUT_DATA_WIDTH-1:0] output_data = 0;

    wire data_valid;
    assign data_valid = (state == DATA_VALID);

    //output logic
    assign rdy_in = running && ((data_valid && !rdy_out) ? 0 : 1);
    assign d_cnt = cnt;
    assign data_out = output_data;
    assign valid_out = data_valid;

    always @(posedge clk) begin
        if (~rst_n) begin
            running <= #TCQ 0;
            cnt <= #TCQ 0;
            state <= #TCQ DATA_INVALID;
        end
        else begin
            running <= #TCQ 1;
            case (state)
                DATA_INVALID: begin
                    if (valid_in) begin
                        output_data[cnt*INPUT_DATA_WIDTH +: INPUT_DATA_WIDTH] <= #TCQ data_in;
                        if (N == 1) begin
                            state <= #TCQ DATA_VALID;
                        end
                        else begin
                            cnt <= #TCQ cnt + 1;
                            state <= #TCQ DATA_PREPARED;
                        end
                    end    
                end
                DATA_PREPARED: begin
                    if (valid_in) begin
                        output_data[cnt*INPUT_DATA_WIDTH +: INPUT_DATA_WIDTH] <= #TCQ data_in;
                        cnt <= #TCQ cnt + 1;
                        if (last_in == 1) begin
                            cnt <= #TCQ 0;
                            state <= #TCQ DATA_VALID;
                        end
                    end
                end
                DATA_VALID: begin
                    if (rdy_out) begin
                        if (valid_in) begin
                            output_data[cnt*INPUT_DATA_WIDTH +: INPUT_DATA_WIDTH] <= #TCQ data_in;
                            if (N > 1) begin
                                cnt <= #TCQ cnt + 1;
                                state <= #TCQ DATA_PREPARED;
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
