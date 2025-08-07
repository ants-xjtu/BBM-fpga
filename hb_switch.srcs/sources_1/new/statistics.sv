`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07/11/2025 01:52:02 PM
// Design Name: 
// Module Name: statistics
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


module statistics #(
    parameter PORT_NUM = 4,
    parameter PORT_WIDTH = 4,
    parameter AXI_PORT_NUM = 4,
    parameter CELL_GLOBAL_NUM_WIDTH = 20,
    parameter CELL_SRAM_ADDR_WIDTH = 12,
    parameter CELL_WBUFFER_ADDR_WIDTH = 6,
    parameter PD_NUM_WIDTH = 32,
    parameter TCQ = 1
)(
    input clk,
    input rst_n,
    // counters
    // PD
    output [PD_NUM_WIDTH:0] total_pd, // total numbers of PD entered switch
    output [PD_NUM_WIDTH:0] accepted_pd, // total numbers of accepted PD 
    output [PD_NUM_WIDTH:0] dropped_pd, // total numbers of dropped PD
    output [PD_NUM_WIDTH:0] buffered_pd, // numbers of PD buffered 
    // cell
    output [CELL_SRAM_ADDR_WIDTH:0] free_sram_cells,
    output [CELL_WBUFFER_ADDR_WIDTH:0] free_wbuffer_cells [0:AXI_PORT_NUM-1],
    input [CELL_WBUFFER_ADDR_WIDTH:0] allocated_wbuffer_cells [0:AXI_PORT_NUM-1],
    // queue
    output [CELL_GLOBAL_NUM_WIDTH:0] pd_global_queue_len [0:AXI_PORT_NUM-1], // numbered as cells
    // control signal
    input pd_enqueue,
    input pd_dequeue,
    input pd_drop,
    input cell_write_en,
    input cell_write_to_dram,
    input [PORT_WIDTH-1:0] cell_write_port,
    input cell_read_en,
    input cell_read_from_dram,
    input [PORT_WIDTH-1:0] cell_read_port
    );

    parameter MAX_CELL_NUM = 1 << CELL_SRAM_ADDR_WIDTH;
    parameter MAX_WBUFFER_CELLS_PER_CHANNEL = 1 << CELL_WBUFFER_ADDR_WIDTH;

    // internal counters
    reg [PD_NUM_WIDTH:0] pd_accepted;
    reg [PD_NUM_WIDTH:0] pd_dropped;
    reg [PD_NUM_WIDTH:0] pd_buffered;

    reg [CELL_GLOBAL_NUM_WIDTH:0] pd_global_queue_len_per_port [0:AXI_PORT_NUM-1];
    reg [CELL_SRAM_ADDR_WIDTH:0] cell_sram_free;

    // outputs
    assign total_pd = pd_accepted + pd_dropped;
    assign accepted_pd = pd_accepted;
    assign dropped_pd = pd_dropped;
    assign buffered_pd = pd_buffered;

    assign free_sram_cells = cell_sram_free;
    assign pd_global_queue_len = pd_global_queue_len_per_port;

    genvar i;
    generate
        for (i = 0; i < PORT_NUM; i = i + 1) begin
            assign free_wbuffer_cells[i] = MAX_WBUFFER_CELLS_PER_CHANNEL - allocated_wbuffer_cells[i];
        end
    endgenerate

    integer j;
    always @(posedge clk) begin
        if (~rst_n) begin
            pd_accepted <= #TCQ 0;
            pd_dropped <= #TCQ 0;
            pd_buffered <= #TCQ 0;
            cell_sram_free <= #TCQ MAX_CELL_NUM;
            for (j = 0; j < PORT_NUM; j = j + 1) begin
                pd_global_queue_len_per_port[j] <= #TCQ 0;
            end
        end
        else begin
            if (pd_enqueue) begin
                pd_accepted <= #TCQ pd_accepted + 1;
                if (~pd_dequeue) begin
                    pd_buffered <= #TCQ pd_buffered + 1;
                end
            end
            if (pd_drop) begin
                pd_dropped <= #TCQ pd_dropped + 1;
            end
            if (pd_dequeue && ~pd_enqueue) begin
                pd_buffered <= #TCQ pd_buffered - 1;
            end
            if (cell_write_en && cell_read_en) begin
                if (cell_write_to_dram && (~cell_read_from_dram)) begin
                    // write to dram and read from sram
                    cell_sram_free <= #TCQ cell_sram_free + 1;
                end
                else if ((~cell_write_to_dram) && cell_read_from_dram) begin
                    // write to sram and read from dram
                    cell_sram_free <= #TCQ cell_sram_free - 1;
                end
                if (cell_write_port != cell_read_port) begin
                    pd_global_queue_len_per_port[cell_write_port] <=#TCQ pd_global_queue_len_per_port[cell_write_port] + 1;
                    pd_global_queue_len_per_port[cell_read_port] <= #TCQ pd_global_queue_len_per_port[cell_read_port] - 1;
                end
            end
            else if (cell_write_en) begin
                if (~cell_write_to_dram) begin
                    cell_sram_free <= #TCQ cell_sram_free - 1;
                end
                pd_global_queue_len_per_port[cell_write_port] <= #TCQ pd_global_queue_len_per_port[cell_write_port] + 1;
            end
            else if (cell_read_en) begin
                if (~cell_read_from_dram) begin
                    cell_sram_free <= #TCQ cell_sram_free + 1;
                end
                pd_global_queue_len_per_port[cell_read_port] <=#TCQ pd_global_queue_len_per_port[cell_read_port] - 1;
            end
        end
    end

endmodule
