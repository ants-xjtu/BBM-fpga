`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07/28/2025 02:03:26 PM
// Design Name: 
// Module Name: switch_core_tb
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


module switch_core_tb(

    );

    parameter PD_WIDTH = 128;
    parameter CELL_DATA_WIDTH = 2048;
    parameter CELL_SRAM_ADDR_WIDTH = 12;
    parameter HBM_BUCKET_ADDR_WIDTH = 20;
    parameter CELL_HBM_ADDR_WIDTH = 23;
    parameter CELL_WBUFFER_ADDR_WIDTH = 6;
    parameter CELL_PREFETCH_ADDR_WIDTH = 8;
    parameter CELL_ID_WIDTH = 64;
    parameter CELL_NUM_WIDTH = 10;
    parameter PKT_LEN_WIDTH = 14;
    parameter PORT_NUM_WIDTH = 4;
    parameter PORT_NUM = 4;
    parameter CHANNEL_NUM = 4;
    parameter CHANNEL_NUM_WIDTH = 4;
    parameter PD_ID_WIDTH = 20;
    parameter PD_NUM_WIDTH = 32;
    localparam INTERLEAVE = 0;
    localparam PARALLEL = 1;
    parameter ADDR_MAP = INTERLEAVE;
    parameter GLOBAL_PD_ADDR_WIDTH = 10;
    parameter PREFETCH_PD_ADDR_WIDTH = 4;

    reg clk;
    reg rst_n;

    reg [PD_WIDTH-1:0] pd_in;
    reg pd_valid_in;
    wire pd_rd;

    wire pd_valid_out;
    wire [PORT_NUM_WIDTH-1:0] port_txmit;

    reg [CELL_DATA_WIDTH-1:0] cell_in;
    reg cell_valid_in;
    wire cell_rd;

    wire cell_valid_out;

    wire [CELL_DATA_WIDTH-1:0] cell_dram_write;
    wire [CELL_HBM_ADDR_WIDTH-1:0] cell_dram_write_addr;
    wire cell_dram_write_en;
    wire [PORT_NUM_WIDTH-1:0] cell_dram_write_port;
    reg [CELL_WBUFFER_ADDR_WIDTH-1:0] next_wbuffer_addr [0:CHANNEL_NUM-1];

    reg [CELL_DATA_WIDTH-1:0] cell_dram_read;
    reg [CELL_WBUFFER_ADDR_WIDTH-1:0] cell_dram_prefetch_addr;
    reg [CELL_ID_WIDTH-1:0] cell_dram_id;
    reg [PORT_NUM_WIDTH-1:0] cell_dram_read_port;
    reg cell_dram_valid;
    wire cell_dram_rd;
    // cell read request to dram
    wire [CELL_HBM_ADDR_WIDTH-1:0] cell_read_dram_addr;
    wire cell_read_dram_valid;
    wire [CELL_WBUFFER_ADDR_WIDTH-1:0] cell_read_wbuffer_addr;
    wire [PD_ID_WIDTH-1:0] cell_read_dram_pd_id;
    wire [CELL_ID_WIDTH-1:0] cell_read_dram_id;
    wire [PORT_NUM_WIDTH-1:0] cell_read_dram_port;
    reg cell_read_dram_rd;
    // counters
    reg [CELL_WBUFFER_ADDR_WIDTH:0] allocated_wbuffer_cells [0:CHANNEL_NUM-1];
    wire [PD_NUM_WIDTH:0] total_pd;
    wire [PD_NUM_WIDTH:0] accepted_pd;
    wire [PD_NUM_WIDTH:0] dropped_pd;
    wire [PD_NUM_WIDTH:0] buffered_pd;

    switch_core #(
        .PD_WIDTH(PD_WIDTH),
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .CELL_SRAM_ADDR_WIDTH(CELL_SRAM_ADDR_WIDTH),
        .HBM_BUCKET_ADDR_WIDTH(HBM_BUCKET_ADDR_WIDTH),
        .CELL_HBM_ADDR_WIDTH(CELL_HBM_ADDR_WIDTH),
        .CELL_WBUFFER_ADDR_WIDTH(CELL_WBUFFER_ADDR_WIDTH),
        .CELL_PREFETCH_ADDR_WIDTH(CELL_PREFETCH_ADDR_WIDTH),
        .CELL_ID_WIDTH(CELL_ID_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .PKT_LEN_WIDTH(PKT_LEN_WIDTH),
        .PORT_NUM_WIDTH(PORT_NUM_WIDTH),
        .PORT_NUM(PORT_NUM),
        .CHANNEL_NUM(CHANNEL_NUM),
        .CHANNEL_NUM_WIDTH(CHANNEL_NUM_WIDTH),
        .PD_ID_WIDTH(PD_ID_WIDTH),
        .PD_NUM_WIDTH(PD_NUM_WIDTH),
        .ADDR_MAP(ADDR_MAP),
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
        .cell_dram_write(cell_dram_write),
        .cell_dram_write_addr(cell_dram_write_addr),
        .cell_dram_write_en(cell_dram_write_en),
        .cell_dram_write_port(cell_dram_write_port),
        .next_wbuffer_addr(next_wbuffer_addr),
        .cell_dram_read(cell_dram_read),
        .cell_dram_prefetch_addr(cell_dram_prefetch_addr),
        .cell_dram_id(cell_dram_id),
        .cell_dram_read_port(cell_dram_read_port),
        .cell_dram_valid(cell_dram_valid),
        .cell_dram_rd(cell_dram_rd),
        .cell_read_dram_addr(cell_read_dram_addr),
        .cell_read_dram_valid(cell_read_dram_valid),
        .cell_read_wbuffer_addr(cell_read_wbuffer_addr),
        .cell_read_dram_pd_id(cell_read_dram_pd_id),
        .cell_read_dram_id(cell_read_dram_id),
        .cell_read_dram_port(cell_read_dram_port),
        .cell_read_dram_rd(cell_read_dram_rd),
        .allocated_wbuffer_cells(allocated_wbuffer_cells),
        .total_pd(total_pd),
        .accepted_pd(accepted_pd),
        .dropped_pd(dropped_pd),
        .buffered_pd(buffered_pd)
    );

    always begin
        #5;
        clk = 1;
        #5;
        clk = 0;
    end

    initial begin
        rst_n = 0;
        pd_valid_in = 0;
        cell_valid_in = 0;
        
        #11
        rst_n = 1;
    end

endmodule
