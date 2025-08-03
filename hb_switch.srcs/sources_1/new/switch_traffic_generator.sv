`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 08/01/2025 07:12:37 PM
// Design Name: 
// Module Name: switch_traffic_generator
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


module switch_traffic_generator #(
    parameter CELL_DATA_WIDTH = 2048,
    parameter PD_WIDTH = 128
)(
    // clock and reset
    input clk,
    input rst_n,
    // pd and cell out
    output [PD_WIDTH-1:0] pd_out,
    output pd_valid_out,
    output pd_rd,
    output [CELL_DATA_WIDTH-1:0] cell_out,
    output cell_valid_out,
    output cell_rd
    );


endmodule
