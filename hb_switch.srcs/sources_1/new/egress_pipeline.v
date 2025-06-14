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
    parameter ADDR_WIDTH = 14,
    parameter DATA_WIDTH = 2048,
    parameter PD_WIDTH = 128
)(
    // clock and reset
    input clk,
    input rst_n,
    // PD port
    input [PD_WIDTH-1:0] PD_in,
    input PD_valid_in,
    output next_PD,
    output [PD_WIDTH-1:0] PD_out,
    output PD_valid_out,
    // cell port
    input [DATA_WIDTH-1:0] cell_in,
    input cell_rdy,
    input [ADDR_WIDTH-1:0] next_cell_addr,
    output [ADDR_WIDTH-1:0] cell_addr,
    output reg cell_read
    );

    parameter PORT_WIDTH = $clog2(PORT_NUM);
    parameter IDLE = 2'b00;
    parameter READ = 2'b01;
    parameter SEND = 2'b10;

    reg [1:0] state;
    reg [PORT_WIDTH-1:0] cnt;
    reg [ADDR_WIDTH-1:0] next_addr;

    assign cell_addr = next_addr;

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
                        end
                    end
                end
                READ: begin
                    state <= SEND;
                end
                SEND: begin
                    if (cnt == PORT_ID) begin
                        if (cell_rdy) begin
                            state <= READ;
                            cell_read = 1;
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
