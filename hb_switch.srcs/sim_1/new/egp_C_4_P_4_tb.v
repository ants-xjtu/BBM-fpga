`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07/06/2025 02:49:10 PM
// Design Name: 
// Module Name: egp_C_4_P_4_tb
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


module egp_C_4_P_4_tb(

    );

    parameter PORT_ID = 2;
    parameter PORT_NUM = 4;
    parameter CELL_ADDR_WIDTH = 12;
    parameter CELL_DATA_WIDTH = 2048;
    parameter PD_WIDTH = 128;

    parameter CELL_NUM_WIDTH = 6;
    parameter PKT_LEN_WIDTH = 16;

    parameter INVALID_CELL_ADDR = {CELL_ADDR_WIDTH{1'bx}};

    reg clk;
    reg rst_n;
    
    reg PD_valid_in;
    wire [PD_WIDTH-1:0] PD_in;
    wire PD_read;

    reg cell_rdy;
    reg cell_in_valid;
    reg [CELL_ADDR_WIDTH-1:0] next_cell_addr;
    reg next_cell_addr_valid;
    wire [CELL_ADDR_WIDTH-1:0] cell_addr;
    wire cell_read;
    wire cell_out_valid;

    reg [CELL_NUM_WIDTH-1:0] cell_num = 4;
    reg [PKT_LEN_WIDTH-1:0] pkt_len = 1024;
    reg [CELL_ADDR_WIDTH-1:0] cell_head = 0;
    reg [CELL_ADDR_WIDTH-1:0] cell_tail = 3;

    assign PD_in = {cell_head, cell_tail, pkt_len, cell_num};

    wire [CELL_ADDR_WIDTH-1:0] d_cell_head;
    wire [CELL_ADDR_WIDTH-1:0] d_cell_tail;
    wire [CELL_NUM_WIDTH-1:0] d_cell_num;
    wire [PKT_LEN_WIDTH-1:0] d_pkt_len;
    wire d_addr_valid;

    egress_pipeline #(
        .PORT_ID(PORT_ID),
        .PORT_NUM(PORT_NUM),
        .CELL_ADDR_WIDTH(CELL_ADDR_WIDTH),
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .PD_WIDTH(PD_WIDTH)
    ) egp (
        .clk(clk),
        .rst_n(rst_n),
        .PD_in(PD_in),
        .PD_valid_in(PD_valid_in),
        .PD_read(PD_read),
        .cell_in_valid(cell_in_valid),
        .cell_rdy(cell_rdy),
        .next_cell_addr(next_cell_addr),
        .next_cell_addr_valid(next_cell_addr_valid),
        .cell_addr(cell_addr),
        .cell_read(cell_read),
        .cell_out_valid(cell_out_valid),
        .d_addr_valid(d_addr_valid)
    );

    always begin
        clk = 1'b1;
        #5;
        clk = 1'b0;
        #5;
    end

    initial begin
        rst_n = 0;
        #11;
        rst_n = 1;
        cell_in_valid = 0;
        next_cell_addr_valid = 0;
        cell_rdy = 1;
        PD_valid_in = 1;

        #40;
        cell_in_valid = 1;
        next_cell_addr_valid = 1;
        next_cell_addr = 1;
        #10;
        cell_in_valid = 0;
        next_cell_addr_valid = 0;
        next_cell_addr = INVALID_CELL_ADDR;
        #30;
        cell_in_valid = 1;
        next_cell_addr_valid = 1;
        next_cell_addr = 2;
        #10;
        cell_in_valid = 0;
        next_cell_addr_valid = 0;
        next_cell_addr = INVALID_CELL_ADDR;
        #30;
        cell_in_valid = 1;
        next_cell_addr_valid = 1;
        next_cell_addr = 3;
        #10;
        cell_in_valid = 0;
        next_cell_addr_valid = 0;
        next_cell_addr = INVALID_CELL_ADDR;
        
        #30;
        cell_head = 4;
        cell_tail = 7;
        cell_in_valid = 1;
        #10;
        cell_in_valid = 0;

        #30;
        cell_in_valid = 1;
        next_cell_addr_valid = 1;
        next_cell_addr = 5;
        #10;
        cell_in_valid = 0;
        next_cell_addr_valid = 0;
        next_cell_addr = INVALID_CELL_ADDR;
        #30;
        cell_in_valid = 1;
        next_cell_addr_valid = 1;
        next_cell_addr = 6;
        #10;
        cell_in_valid = 0;
        next_cell_addr_valid = 0;
        next_cell_addr = INVALID_CELL_ADDR;
        #30;
        cell_in_valid = 1;
        next_cell_addr_valid = 1;
        next_cell_addr = 7;
        #10;
        cell_in_valid = 0;
        next_cell_addr_valid = 0;
        next_cell_addr = INVALID_CELL_ADDR;

        #30;
        PD_valid_in = 0;
        #20;
        PD_valid_in = 1;
        cell_head = 8;
        cell_tail = 11;
        #20;
        cell_in_valid = 1;
        next_cell_addr_valid = 1;
        next_cell_addr = 9;
        #10;
        cell_in_valid = 0;
        next_cell_addr_valid = 0;
        next_cell_addr = INVALID_CELL_ADDR;
        #30;
        cell_in_valid = 1;
        next_cell_addr_valid = 1;
        next_cell_addr = 10;
        #10;
        cell_in_valid = 0;
        next_cell_addr_valid = 0;
        next_cell_addr = INVALID_CELL_ADDR;
        #10;
        cell_rdy = 0;
        #20;
        cell_rdy = 1;

        #40;
        cell_in_valid = 1;
        next_cell_addr_valid = 1;
        next_cell_addr = 11;
        #10;
        cell_in_valid = 0;
        next_cell_addr_valid = 0;
        next_cell_addr = INVALID_CELL_ADDR;

        #30;
        cell_in_valid = 1;
        PD_valid_in = 0;
        cell_rdy = 0;
        #10;
        cell_in_valid = 0;

        #20;
        cell_rdy = 1; // check address valid

    end


endmodule
