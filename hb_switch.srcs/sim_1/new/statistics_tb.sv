`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07/11/2025 05:35:16 PM
// Design Name: 
// Module Name: statistics_tb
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


module statistics_tb(

    );

    parameter PORT_NUM = 4;
    parameter CHANNEL_NUM = 4;
    parameter CELL_SRAM_WIDTH = 20;
    parameter CELL_WBUFFER_WIDTH = 10;
    parameter PD_NUM_WIDTH = 32;

    parameter MAX_SRAM_CELLS = 1 << 12;
    parameter MAX_WBUFFER_CELLS_PER_CHANNEL = 1 << 8;

    reg clk;
    reg rst_n;
    wire [PD_NUM_WIDTH-1:0] total_PD;
    wire [PD_NUM_WIDTH-1:0] accepted_PD;
    wire [PD_NUM_WIDTH-1:0] dropped_PD;
    wire [PD_NUM_WIDTH-1:0] buffered_PD;
    wire [CELL_SRAM_WIDTH-1:0] free_sram_cells;
    wire [CELL_WBUFFER_WIDTH-1:0] free_wbuffer_cells [0:CHANNEL_NUM-1];
    reg [CELL_WBUFFER_WIDTH-1:0] allocated_wbuffer_cells [0:CHANNEL_NUM-1];

    wire [CELL_SRAM_WIDTH-1:0] queue_len [0:PORT_NUM-1];
    reg PD_in;
    reg PD_out;
    reg PD_drop;
    reg cell_in;
    reg [$clog2(PORT_NUM)-1:0] port_in;
    reg cell_out;
    reg [$clog2(PORT_NUM)-1:0] port_out;

    statistics #(
        .PORT_NUM(PORT_NUM),
        .CHANNEL_NUM(CHANNEL_NUM),
        .CELL_SRAM_WIDTH(CELL_SRAM_WIDTH),
        .CELL_WBUFFER_WIDTH(CELL_WBUFFER_WIDTH),
        .PD_NUM_WIDTH(PD_NUM_WIDTH)
    ) st (
        .clk(clk),
        .rst_n(rst_n),
        .total_PD(total_PD),
        .accepted_PD(accepted_PD),
        .dropped_PD(dropped_PD),
        .buffered_PD(buffered_PD),
        .free_sram_cells(free_sram_cells),
        .free_wbuffer_cells(free_wbuffer_cells),
        .allocated_wbuffer_cells(allocated_wbuffer_cells),
        .queue_len(queue_len),
        .PD_in(PD_in),
        .PD_out(PD_out),
        .PD_drop(PD_drop),
        .cell_in(cell_in),
        .port_in(port_in),
        .cell_out(cell_out),
        .port_out(port_out)
    );

    always begin
        clk = 1'b1;
        #5;
        clk = 1'b0;
        #5;
    end

    
    integer i;
    initial begin
        rst_n = 0;
        #11
        rst_n = 1;
        PD_in = 0;
        PD_out = 0;
        PD_drop = 0;
        cell_in = 0;
        cell_out = 0;
        port_in = 0;
        port_out = 0;
        for (i = 0; i < PORT_NUM ; i = i + 1) begin
            allocated_wbuffer_cells[i] = 0;
        end

        #10
        cell_in = 1;
        port_in = 1;

        #40
        PD_in = 1;
        port_in = 2;

        #10
        PD_in = 0;

        #30
        PD_in = 1;
        port_in = 0;

        #10
        PD_in = 0;

        #30
        PD_in = 1;

        #10
        PD_in = 0;

        #10
        cell_out = 1;
        port_out = 1;

        #20
        PD_in = 1;

        #10
        PD_in = 0;

        #10
        PD_out = 1;
        port_out = 0;

        #10
        PD_out = 0;

        #10
        PD_in = 1;
        cell_in = 0;

        #10
        PD_in = 0;

        #10;
        PD_out = 1;
        cell_out = 0;

        #10;
        PD_out = 0;

        #10
        PD_drop = 1;

        #20
        PD_drop = 0;

        #10
        cell_in = 1;
        port_in = 1;

        #10
        allocated_wbuffer_cells[1] = allocated_wbuffer_cells[1] + 1;

        #10;
        allocated_wbuffer_cells[1] = allocated_wbuffer_cells[1] + 1;

        #10
        allocated_wbuffer_cells[1] = allocated_wbuffer_cells[1] + 1;

        #10
        allocated_wbuffer_cells[1] = allocated_wbuffer_cells[1] + 1;
        PD_in = 1;
        cell_in = 0;

        #10
        PD_in = 0;

    end

endmodule
