`timescale 1ns / 1ps

module sram_enqueue #(
    parameter CELL_DATA_WIDTH = 4096,
    parameter SRAM_ADDR_WIDTH = 12,
    parameter CELL_NUM_WIDTH = 5,
    parameter PORT_WIDTH = 3,
    parameter PORT_NUM = 8,
    parameter TCQ = 1
)(
    input clk,
    input rst_n,
    // pkt in
    input [CELL_DATA_WIDTH-1:0] cell_to_sram,
    input [PORT_WIDTH-1:0] cell_to_sram_port,
    input [CELL_NUM_WIDTH-1:0] cell_num_in,
    input [SRAM_ADDR_WIDTH-1:0] sram_write_addr,
    // sram enqueue
    input sram_enqueue,
    output reg [PORT_WIDTH-1:0] sram_enqueue_port,
    output reg [CELL_NUM_WIDTH-1:0] sram_enqueue_cell_num,
    output reg [SRAM_ADDR_WIDTH-1:0] sram_enqueue_start_buffer,
    // start signal
    output reg running
    );
    
    assign sram_enqueue_cell_num = cell_num_in;
    assign sram_enqueue_port = cell_to_sram_port;
    assign sram_enqueue_start_buffer = sram_write_addr;
    
    assign running = 1'b1;

endmodule
