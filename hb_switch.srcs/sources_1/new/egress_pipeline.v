`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 06/12/2025 04:10:08 PM
// Design Name: 
// Module Name: egress_pipeline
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


module egress_pipeline #(
    parameter PORT_ID = 0,
    parameter PORT_NUM = 4,
    parameter CELL_ADDR_WIDTH = 12,
    parameter CELL_DATA_WIDTH = 2048,
    parameter PD_WIDTH = 128
)(
    // clock and reset
    input clk,
    input rst_n,
    // PD port
    input [PD_WIDTH-1:0] PD_in,
    input PD_valid_in,
    output reg PD_read, // whether to read next PD
    // cell port
    input [CELL_DATA_WIDTH-1:0] cell_in,
    input cell_in_valid,
    input cell_rdy, // whether cell is in prefetch buffer
    input [CELL_ADDR_WIDTH-1:0] next_cell_addr,
    input next_cell_addr_valid,
    output [CELL_ADDR_WIDTH-1:0] cell_addr,
    output reg cell_read, // whether to read next cell
    output [CELL_DATA_WIDTH-1:0] cell_out,
    output cell_out_valid
    );

    parameter PORT_WIDTH = $clog2(PORT_NUM);
    parameter IDLE = 2'b00;
    parameter READ = 2'b01;
    parameter SEND = 2'b10;

    parameter CELL_NUM_WIDTH = 6;
    parameter PKT_LEN_WIDTH = 16;
    parameter INVALID_CELL_ADDR = {{CELL_ADDR_WIDTH}{1'b1}};

    reg [1:0] state;
    reg [PORT_WIDTH-1:0] cnt;
    reg new_PD;

    assign cell_num = PD_in[CELL_NUM_WIDTH-1:0];
    assign cell_tail = PD_in[CELL_ADDR_WIDTH + PKT_LEN_WIDTH + CELL_ADDR_WIDTH - 1: CELL_ADDR_WIDTH + PKT_LEN_WIDTH];
    assign cell_head 
        = PD_in[CELL_ADDR_WIDTH + PKT_LEN_WIDTH + 2 * CELL_ADDR_WIDTH - 1: CELL_ADDR_WIDTH + PKT_LEN_WIDTH + CELL_ADDR_WIDTH];

    // output
    assign cell_out_valid = cell_in_valid;
    assign cell_out = cell_in;
    assign cell_addr = (PD_valid_in) ? cell_head : ((next_cell_addr_valid) ? next_cell_addr : INVALID_CELL_ADDR);

    always @(posedge clk) begin
        if (~rst_n) begin
            cnt <= 0;
        end
        else begin
            cnt <= cnt + 1;
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            state <= IDLE;
        end
        else begin
            case (state)
                IDLE: begin
                    if (cnt == PORT_ID) begin
                        if (cell_rdy) begin
                            state <= READ;
                            cell_read = 1;
                            if (next_cell_addr == cell_tail) begin
                                PD_read <= 1;
                            end
                        end
                    end
                end
                READ: begin
                    if (PORT_NUM > 1) begin
                        state <= SEND;
                        cell_read <= 0; // reset read enable
                        PD_read <= 0;
                    end
                    else begin // case for one port
                        if (cell_rdy) begin
                            state <= READ;
                            cell_read = 1;
                            if (next_cell_addr == cell_tail) begin
                                PD_read <= 1;
                            end
                        end
                    end
                end
                SEND: begin
                    if (cnt == PORT_ID) begin
                        if (cell_rdy) begin
                            state <= READ;
                            cell_read = 1;
                            if (next_cell_addr == cell_tail) begin
                                PD_read <= 1;
                                new_PD <= 1;
                            end
                        end
                        else begin
                            state <= IDLE;
                        end
                    end
                end
            endcase
        end
    end


endmodule
