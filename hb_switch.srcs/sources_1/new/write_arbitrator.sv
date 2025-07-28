`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07/24/2025 09:48:35 PM
// Design Name: 
// Module Name: write_arbitrator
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


module write_arbitrator #(
    parameter CELL_DATA_WIDTH = 2048,
    parameter CELL_PREFETCH_ADDR_WIDTH = 8,
    parameter CELL_ID_WIDTH = 64
)(
    // cell sram port
    input [CELL_DATA_WIDTH-1:0] cell_sram, // cell from sram
    input [CELL_PREFETCH_ADDR_WIDTH-1:0] cell_sram_prefetch_addr, // write address of cell from sram
    input [CELL_ID_WIDTH-1:0] cell_sram_id,
    input cell_sram_valid,
    output reg cell_sram_rd,
    // cell dram port
    input [CELL_DATA_WIDTH-1:0] cell_dram, // cell from dram
    input [CELL_PREFETCH_ADDR_WIDTH-1:0] cell_dram_prefetch_addr, // write address of cell from dram
    input [CELL_ID_WIDTH-1:0] cell_dram_id,
    input cell_dram_valid,
    output reg cell_dram_rd,
    // output 
    output reg [CELL_DATA_WIDTH-1:0] cell_out,
    output reg [CELL_PREFETCH_ADDR_WIDTH-1:0] cell_out_prefetch_addr,
    output cell_valid_out
    );

    assign cell_valid_out = cell_sram_valid || cell_dram_valid;

    always @(*) begin
        if (cell_sram_valid && cell_dram_valid) begin
            if (cell_sram_id < cell_dram_id) begin
                cell_out = cell_sram;
                cell_out_prefetch_addr = cell_sram_prefetch_addr;
                cell_sram_rd = 1;
                cell_dram_rd = 0;
            end
            else begin
                cell_out = cell_dram;
                cell_out_prefetch_addr = cell_dram_prefetch_addr;
                cell_sram_rd = 0;
                cell_dram_rd = 1;
            end
        end
        else if (cell_sram_valid) begin
            cell_out = cell_sram;
            cell_out_prefetch_addr = cell_sram_prefetch_addr;
            cell_sram_rd = 1;
            cell_dram_rd = 0;
        end 
        else if (cell_dram_valid) begin
            cell_out = cell_dram;
            cell_out_prefetch_addr = cell_dram_prefetch_addr;
            cell_sram_rd = 0;
            cell_dram_rd = 1;
        end
        else begin
            cell_sram_rd = 0;
            cell_dram_rd = 0;
        end
    end
endmodule
