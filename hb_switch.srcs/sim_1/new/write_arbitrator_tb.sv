`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07/26/2025 05:15:33 PM
// Design Name: 
// Module Name: write_arbitrator_tb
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


module write_arbitrator_tb(

    );

    parameter CELL_DATA_WIDTH = 2048;
    parameter CELL_PREFETCH_ADDR_WIDTH = 8;
    parameter CELL_ID_WIDTH = 64;

    reg [CELL_DATA_WIDTH-1:0] cell_sram;
    reg cell_sram_valid;
    reg [CELL_ID_WIDTH-1:0] cell_sram_id;
    reg [CELL_PREFETCH_ADDR_WIDTH-1:0] cell_sram_prefetch_addr;
    wire cell_sram_rd;

    reg [CELL_DATA_WIDTH-1:0] cell_dram;
    reg cell_dram_valid;
    reg [CELL_ID_WIDTH-1:0] cell_dram_id;
    reg [CELL_PREFETCH_ADDR_WIDTH-1:0] cell_dram_prefetch_addr;
    wire cell_dram_rd;

    wire [CELL_DATA_WIDTH-1:0] cell_out;
    wire [CELL_PREFETCH_ADDR_WIDTH-1:0] cell_out_prefetch_addr;
    wire cell_valid_out;

    write_arbitrator #(
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .CELL_PREFETCH_ADDR_WIDTH(CELL_PREFETCH_ADDR_WIDTH),
        .CELL_ID_WIDTH(CELL_ID_WIDTH)
    ) write_arbitrator_i (
        .cell_sram(cell_sram),
        .cell_sram_id(cell_sram_id),
        .cell_sram_prefetch_addr(cell_sram_prefetch_addr),
        .cell_sram_valid(cell_sram_valid),
        .cell_sram_rd(cell_sram_rd),
        .cell_dram(cell_dram),
        .cell_dram_id(cell_dram_id),
        .cell_dram_prefetch_addr(cell_dram_prefetch_addr),
        .cell_dram_valid(cell_dram_valid),
        .cell_dram_rd(cell_dram_rd),
        .cell_out(cell_out),
        .cell_out_prefetch_addr(cell_out_prefetch_addr),
        .cell_valid_out(cell_valid_out)
    );

    initial begin
        cell_sram_valid = 0;
        cell_dram_valid = 0;
        #40
        cell_sram_valid = 1;
        cell_sram = 1 << 1536;
        cell_sram_id = 4;
        cell_sram_prefetch_addr = 12;
        #10
        cell_sram += 1 << 1536;
        cell_sram_id += 1;
        cell_sram_prefetch_addr += 1;
        #10
        cell_sram += 1 << 1536;
        cell_sram_id += 1;
        cell_sram_prefetch_addr += 1;
        #10
        cell_sram += 1 << 1536;
        cell_sram_id += 1;
        cell_sram_prefetch_addr += 1;
        #10
        cell_sram += 1 << 1536;
        cell_sram_id += 1;
        cell_sram_prefetch_addr += 1;
        cell_dram = 2 << 1536;
        cell_dram_prefetch_addr = 20;
        cell_dram_id = 0;
        cell_dram_valid = 1;
        #10
        cell_dram += 1 << 1536;
        cell_dram_id += 1;
        cell_dram_prefetch_addr += 1;
        #10
        cell_dram += 1 << 1536;
        cell_dram_id += 1;
        cell_dram_prefetch_addr += 1;
        #10
        cell_dram += 1 << 1536;
        cell_dram_id += 1;
        cell_dram_prefetch_addr += 1;
        #10
        cell_dram += 1 << 1536;
        cell_dram_id = 40;
        cell_dram_prefetch_addr = 32;
        #10
        cell_sram += 1 << 1536;
        cell_sram_id += 1;
        cell_sram_prefetch_addr += 1;
        #10
        cell_sram += 1 << 1536;
        cell_sram_id += 1;
        cell_sram_prefetch_addr += 1;
        #10
        cell_sram += 1 << 1536;
        cell_sram_id += 1;
        cell_sram_prefetch_addr += 1;
        #10
        cell_sram_valid = 0;
        #10
        cell_dram += 1 << 1536;
        cell_dram_id += 1;
        cell_dram_prefetch_addr += 1;
        #10
        cell_dram += 1 << 1536;
        cell_dram_id += 1;
        cell_dram_prefetch_addr += 1;
        #10
        cell_dram += 1 << 1536;
        cell_dram_id += 1;
        cell_dram_prefetch_addr += 1;
        #10
        cell_dram_valid = 0;

    end

endmodule
