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
    parameter PORT_WIDTH = 4;
    parameter AXI_PORT_NUM = 4;
    parameter CELL_SRAM_ADDR_WIDTH = 12;
    parameter CELL_WBUFFER_ADDR_WIDTH = 6;
    parameter CELL_GLOBAL_NUM_WIDTH = 20;
    parameter PD_NUM_WIDTH = 32;

    parameter MAX_SRAM_CELLS = 1 << CELL_SRAM_ADDR_WIDTH;
    parameter MAX_WBUFFER_CELLS_PER_CHANNEL = 1 << CELL_WBUFFER_ADDR_WIDTH;

    reg clk;
    reg rst_n;
    wire [PD_NUM_WIDTH:0] total_pd;
    wire [PD_NUM_WIDTH:0] accepted_pd;
    wire [PD_NUM_WIDTH:0] dropped_pd;
    wire [PD_NUM_WIDTH:0] buffered_pd;
    wire [CELL_SRAM_ADDR_WIDTH:0] free_sram_cells;
    wire [CELL_WBUFFER_ADDR_WIDTH:0] free_wbuffer_cells [0:AXI_PORT_NUM-1];
    reg [CELL_WBUFFER_ADDR_WIDTH:0] allocated_wbuffer_cells [0:AXI_PORT_NUM-1];

    wire [CELL_GLOBAL_NUM_WIDTH:0] pd_global_queue_len [0:PORT_NUM-1];
    reg pd_enqueue;
    reg pd_dequeue;
    reg pd_drop;
    reg cell_write_en;
    reg [PORT_WIDTH-1:0] cell_write_port;
    reg cell_read_en;
    reg [PORT_WIDTH-1:0] cell_read_port;

    statistics #(
        .PORT_NUM(PORT_NUM),
        .AXI_PORT_NUM(AXI_PORT_NUM),
        .CELL_GLOBAL_NUM_WIDTH(CELL_GLOBAL_NUM_WIDTH),
        .CELL_SRAM_ADDR_WIDTH(CELL_SRAM_ADDR_WIDTH),
        .CELL_WBUFFER_ADDR_WIDTH(CELL_WBUFFER_ADDR_WIDTH),
        .PORT_WIDTH(PORT_WIDTH),
        .PD_NUM_WIDTH(PD_NUM_WIDTH)
    ) statistics_i (
        .clk(clk),
        .rst_n(rst_n),
        .total_pd(total_pd),
        .accepted_pd(accepted_pd),
        .dropped_pd(dropped_pd),
        .buffered_pd(buffered_pd),
        .free_sram_cells(free_sram_cells),
        .free_wbuffer_cells(free_wbuffer_cells),
        .allocated_wbuffer_cells(allocated_wbuffer_cells),
        .pd_global_queue_len(pd_global_queue_len),
        .pd_enqueue(pd_enqueue),
        .pd_dequeue(pd_dequeue),
        .pd_drop(pd_drop),
        .cell_write_en(cell_write_en),
        .cell_write_port(cell_write_port),
        .cell_read_en(cell_read_en),
        .cell_read_port(cell_read_port)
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
        pd_enqueue = 0;
        pd_dequeue = 0;
        pd_drop = 0;
        cell_write_en = 0;
        cell_read_en = 0;
        cell_write_port = 0;
        cell_read_port = 0;
        for (i = 0; i < PORT_NUM ; i = i + 1) begin
            allocated_wbuffer_cells[i] = 0;
        end

        #10
        cell_write_en = 1;
        cell_write_port = 1;

        #40
        pd_enqueue = 1;
        cell_write_port = 2;

        #10
        pd_enqueue = 0;

        #30
        pd_enqueue = 1;
        cell_write_port = 0;

        #10
        pd_enqueue = 0;

        #30
        pd_enqueue = 1;

        #10
        pd_enqueue = 0;

        #10
        cell_read_en = 1;
        cell_read_port = 1;

        #20
        pd_enqueue = 1;

        #10
        pd_enqueue = 0;

        #10
        pd_dequeue = 1;
        cell_read_port = 0;

        #10
        pd_dequeue = 0;

        #10
        pd_enqueue = 1;
        cell_write_en = 0;

        #10
        pd_enqueue = 0;

        #10;
        pd_dequeue = 1;
        cell_read_en = 0;

        #10;
        pd_dequeue = 0;

        #10
        pd_drop = 1;

        #20
        pd_drop = 0;

        #10
        cell_read_en = 1;
        cell_read_port = 1;

        #10
        allocated_wbuffer_cells[1] = allocated_wbuffer_cells[1] + 1;

        #10;
        allocated_wbuffer_cells[1] = allocated_wbuffer_cells[1] + 1;

        #10
        allocated_wbuffer_cells[1] = allocated_wbuffer_cells[1] + 1;

        #10
        allocated_wbuffer_cells[1] = allocated_wbuffer_cells[1] + 1;
        pd_enqueue = 1;
        cell_read_en = 0;

        #10
        pd_enqueue = 0;

    end

endmodule
