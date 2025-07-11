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
    parameter CHANNEL_NUM = 4,
    parameter CELL_SRAM_WIDTH = 20,
    parameter CELL_WBUFFER_WIDTH = 10,
    parameter PD_NUM_WIDTH = 32,
    parameter TCQ = 1
)(
    input clk,
    input rst_n,
    // counters
    // PD
    output [PD_NUM_WIDTH-1:0] total_PD, // total numbers of PD entered switch
    output [PD_NUM_WIDTH-1:0] accepted_PD, // total numbers of accepted PD 
    output [PD_NUM_WIDTH-1:0] dropped_PD, // total numbers of dropped PD
    output [PD_NUM_WIDTH-1:0] buffered_PD, // numbers of PD buffered 
    // cell
    output [CELL_SRAM_WIDTH-1:0] free_sram_cells,
    output [CELL_WBUFFER_WIDTH-1:0] free_wbuffer_cells [0:CHANNEL_NUM-1],
    input [CELL_WBUFFER_WIDTH-1:0] allocated_wbuffer_cells [0:CHANNEL_NUM-1],
    // queue
    output [CELL_SRAM_WIDTH-1:0] queue_len [0:PORT_NUM-1], // numbered as cells
    // control signal
    input PD_in,
    input PD_out,
    input PD_drop,
    input cell_in,
    input [$clog2(PORT_NUM)-1:0] port_in,
    input cell_out,
    input [$clog2(PORT_NUM)-1:0] port_out
    );

    parameter MAX_SRAM_CELLS = 1 << 12;
    parameter MAX_WBUFFER_CELLS_PER_CHANNEL = 1 << 8;

    // internal counters
    reg [PD_NUM_WIDTH-1:0] PD_accepted;
    reg [PD_NUM_WIDTH-1:0] PD_dropped;
    reg [PD_NUM_WIDTH-1:0] PD_buffered;

    reg [CELL_SRAM_WIDTH-1:0] queue_len_per_port [0:PORT_NUM-1];
    reg [CELL_SRAM_WIDTH-1:0] cell_sram_free;

    // outputs
    assign total_PD = PD_accepted + PD_dropped;
    assign accepted_PD = PD_accepted;
    assign dropped_PD = PD_dropped;
    assign buffered_PD = PD_buffered;

    assign free_sram_cells = cell_sram_free;
    assign queue_len = queue_len_per_port;

    genvar i;
    generate
        for (i = 0; i < PORT_NUM; i = i + 1) begin
            assign free_wbuffer_cells[i] = MAX_WBUFFER_CELLS_PER_CHANNEL - allocated_wbuffer_cells[i];
        end
    endgenerate

    integer j;
    always @(posedge clk) begin
        if (~rst_n) begin
            PD_accepted <= #TCQ 0;
            PD_dropped <= #TCQ 0;
            PD_buffered <= #TCQ 0;
            cell_sram_free <= #TCQ MAX_SRAM_CELLS;
            for (j = 0; j < PORT_NUM; j = j + 1) begin
                queue_len_per_port[i] <= 0;
            end
        end
        else begin
            if (PD_in) begin
                PD_accepted <= PD_accepted + 1;
                if (~PD_out) begin
                    PD_buffered <= PD_buffered + 1;
                end
            end
            if (PD_drop) begin
                PD_dropped <= PD_dropped + 1;
            end
            if (PD_out && ~PD_in) begin
                PD_buffered <= PD_buffered - 1;
            end
            if (cell_in && cell_out) begin
                if (port_in != port_out) begin
                    queue_len_per_port[port_in] <= queue_len_per_port[port_in] + 1;
                    queue_len_per_port[port_out] <= queue_len_per_port[port_out] - 1;
                end
            end
            else if (cell_in) begin
                cell_sram_free <= cell_sram_free - 1;
                queue_len_per_port[port_in] <= queue_len_per_port[port_in] + 1;
            end
            else if (cell_out) begin
                cell_sram_free <= cell_sram_free + 1;
                queue_len_per_port[port_out] <= queue_len_per_port[port_out] - 1;
            end
        end
    end

endmodule
