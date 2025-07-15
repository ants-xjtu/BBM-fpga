`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07/15/2025 10:34:01 PM
// Design Name: 
// Module Name: fwft_fifo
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


module fwft_fifo #(
    parameter DATA_WIDTH = 8,
    parameter DEPTH = 8,
    parameter TCQ = 1
)(
    // clock and reset
    input clk,
    input rst_n,
    // read ports
    input rd_en,
    output [DATA_WIDTH-1:0] dout,
    output empty,
    // write ports
    input wr_en,
    input [DATA_WIDTH-1:0] din,
    output full,
    // cnt
    output [$clog2(DEPTH):0] d_cnt
    );

    // TODO

endmodule
