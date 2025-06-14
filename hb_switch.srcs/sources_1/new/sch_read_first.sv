`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 05/11/2025 04:30:55 PM
// Design Name: 
// Module Name: sch_read_first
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


module sch_read_first #(
    parameter DATA_WIDTH = 28
)(
    // data input
    input [DATA_WIDTH-1:0] rqueue_data,
    input r_valid,
    output reg r_rd_en,
    input [DATA_WIDTH-1:0] wqueue_data,
    input w_valid,
    output reg w_rd_en,
    // data output
    output reg [DATA_WIDTH-1:0] data_out,
    output reg valid_out,
    input rdy_out
    );

    always @(*) begin
        if (w_valid != 1 && r_valid != 1) begin
            valid_out = 0;
        end
        else if (r_valid == 1'b1) begin
            data_out = rqueue_data;
            valid_out = 1;
            w_rd_en = 0;
            r_rd_en = rdy_out;
        end
        else if (w_valid == 1'b1) begin
            data_out = wqueue_data;
            valid_out = 1;
            r_rd_en = 0;
            w_rd_en = rdy_out;
        end
    end    

endmodule
