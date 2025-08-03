`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 08/01/2025 04:46:43 PM
// Design Name: 
// Module Name: switch_top_sram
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


module switch_top_sram #(
    parameter CELL_DATA_WIDTH = 2048,
    parameter PD_WIDTH = 128,
    parameter PORT_WIDTH = 4,
    parameter PORT_NUM = 4,
    parameter PD_NUM_WIDTH = 32,
    parameter CELL_GLOBAL_NUM_WIDTH = 12,
    parameter CELL_SRAM_ADDR_WIDTH = 12,
    parameter CELL_PREFETCH_ADDR_WIDTH = 8,
    parameter CELL_ID_WIDTH = 64,
    parameter CELL_NUM_WIDTH = 6,
    parameter PKT_LEN_WIDTH = 14,
    parameter PD_ID_WIDTH = 20,
    parameter GLOBAL_PD_ADDR_WIDTH = 10,
    parameter PREFETCH_PD_ADDR_WIDTH = 4
)(
    // clock and reset
    input clk,
    input clk_n,
    // cell input
    input [CELL_DATA_WIDTH-1:0] cell_in,
    input cell_valid_in,
    output cell_rd,
    // PD input
    input [PD_WIDTH-1:0] pd_in,
    input pd_valid_in,
    output pd_rd,
    // cell output
    output cell_valid_out,
    // PD output
    output [PORT_WIDTH-1:0] port_txmit,
    output pd_valid_out,
    // output counters
    output [PD_NUM_WIDTH:0] total_pd,
    output [PD_NUM_WIDTH:0] accepted_pd,
    output [PD_NUM_WIDTH:0] buffered_pd,
    output [PD_NUM_WIDTH:0] dropped_pd,
    output [CELL_GLOBAL_NUM_WIDTH:0] pd_global_queue_len [0:PORT_NUM-1] 
    );

    switch_core #(
        .PD_WIDTH(PD_WIDTH),
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .CELL_SRAM_ADDR_WIDTH(CELL_SRAM_ADDR_WIDTH),
        .CELL_PREFETCH_ADDR_WIDTH(CELL_PREFETCH_ADDR_WIDTH),
        .CELL_ID_WIDTH(CELL_ID_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .PKT_LEN_WIDTH(PKT_LEN_WIDTH),
        .PORT_NUM(PORT_NUM),
        .PD_ID_WIDTH(PD_ID_WIDTH),
        .PD_NUM_WIDTH(PD_NUM_WIDTH),
        .GLOBAL_PD_ADDR_WIDTH(GLOBAL_PD_ADDR_WIDTH),
        .PREFETCH_PD_ADDR_WIDTH(PREFETCH_PD_ADDR_WIDTH)
    ) switch_core_i (
        .clk(clk),
        .rst_n(rst_n),
        .pd_in(pd_in),
        .pd_valid_in(pd_valid_in),
        .pd_rd(pd_rd),
        .pd_valid_out(pd_valid_out),
        .port_txmit(port_txmit),
        .cell_in(cell_in),
        .cell_valid_in(cell_valid_in),
        .cell_rd(cell_rd),
        .cell_valid_out(cell_valid_out),
        .pd_global_queue_len(pd_global_queue_len),
        .total_pd(total_pd),
        .accepted_pd(accepted_pd),
        .dropped_pd(dropped_pd),
        .buffered_pd(buffered_pd)
    );

endmodule
