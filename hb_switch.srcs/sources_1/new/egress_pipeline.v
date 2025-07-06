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
    parameter PD_WIDTH = 128,
    parameter TCQ = 1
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
    output cell_out_valid,
    // debug
    output [CELL_ADDR_WIDTH-1:0] d_cell_head,
    output [CELL_ADDR_WIDTH-1:0] d_cell_tail,
    output [5:0] d_cell_num,
    output [15:0] d_pkt_len,
    output d_addr_valid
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
    reg [CELL_ADDR_WIDTH-1:0] next_addr; // store next cell address
    reg addr_valid;

    wire [CELL_NUM_WIDTH-1:0] cell_num = PD_in[CELL_NUM_WIDTH-1:0];
    wire [PKT_LEN_WIDTH-1:0] pkt_len = PD_in[CELL_NUM_WIDTH + PKT_LEN_WIDTH -1:CELL_NUM_WIDTH];
    wire [CELL_ADDR_WIDTH-1:0] cell_tail = PD_in[CELL_NUM_WIDTH + PKT_LEN_WIDTH + CELL_ADDR_WIDTH - 1: CELL_NUM_WIDTH + PKT_LEN_WIDTH];
    wire [CELL_ADDR_WIDTH-1:0] cell_head 
        = PD_in[CELL_NUM_WIDTH + PKT_LEN_WIDTH + 2 * CELL_ADDR_WIDTH - 1: CELL_NUM_WIDTH + PKT_LEN_WIDTH + CELL_ADDR_WIDTH];

    // output
    assign cell_out_valid = cell_in_valid;
    assign cell_out = cell_in;
    assign cell_addr = (PORT_NUM > 1) ? next_addr : ((next_cell_addr_valid) ? next_cell_addr : cell_head);

    assign d_addr_valid = addr_valid;

    always @(posedge clk) begin
        if (~rst_n) begin
            cnt <= #TCQ 0;
            addr_valid <= #TCQ 0;
            PD_read <= #TCQ 0;
            cell_read <= #TCQ 0;
        end
        else begin
            cnt <= #TCQ cnt + 1;
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            state <= #TCQ IDLE;
        end
        else begin
            if (next_cell_addr_valid) begin
                next_addr <= #TCQ next_cell_addr;
            end
            else if (addr_valid == 0 && PD_valid_in) begin
                next_addr <= #TCQ cell_head;
                addr_valid <= #TCQ 1;
            end
            case (state)
                IDLE: begin
                    if (cnt == PORT_ID) begin
                        if (cell_rdy && (addr_valid || PD_valid_in)) begin
                            state <= #TCQ READ;
                            cell_read <= #TCQ 1;
                            if (cell_addr == cell_tail) begin
                                PD_read <= #TCQ 1;
                            end
                        end
                    end
                end
                READ: begin
                    if (PORT_NUM > 1) begin
                        state <= #TCQ SEND;
                        cell_read <= #TCQ 0; // reset read enable
                        PD_read <= #TCQ 0;
                        if (PD_read) begin
                            addr_valid <= #TCQ 0;
                        end
                    end
                    else begin // case for one port
                        if (cell_rdy && (addr_valid || PD_valid_in)) begin
                            state <= #TCQ READ;
                            cell_read <= #TCQ 1;
                            if (cell_addr == cell_tail) begin
                                PD_read <= #TCQ 1;
                            end
                        end
                        else begin
                            state <= #TCQ IDLE;
                        end
                    end
                end
                SEND: begin
                    if (cnt == PORT_ID) begin
                        if (cell_rdy && (addr_valid || PD_valid_in)) begin
                            state <= #TCQ READ;
                            cell_read <= #TCQ 1;
                            if (cell_addr == cell_tail) begin
                                PD_read <= #TCQ 1;
                            end
                        end
                        else begin
                            state <= #TCQ IDLE;
                        end
                    end
                end
            endcase
        end
    end


endmodule
