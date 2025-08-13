`timescale 1ns / 1ps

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
