`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07/14/2025 06:52:54 PM
// Design Name: 
// Module Name: admission_C_4_tb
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


module admission_C_4_tb(

    );

    parameter PD_WIDTH = 128;
    parameter CELL_DATA_WIDTH = 2048;
    parameter CELL_ADDR_WIDTH = 20;
    parameter CELL_NUM_WIDTH = 6;
    parameter PKT_LEN_WIDTH = 16;
    parameter PORT_NUM_WIDTH = 4;
    parameter PORT_NUM = 4;
    parameter CELL_SRAM_WIDTH = 20;
    parameter CELL_WBUFFER_WIDTH = 10;
    parameter CHANNEL_NUM = 4;
    parameter CHANNEL_NUM_WIDTH = 4;

    parameter CELL_NUM_START = 0;
    parameter PKT_LEN_START = CELL_NUM_START + CELL_NUM_WIDTH;
    parameter CELL_TAIL_START = PKT_LEN_START + PKT_LEN_WIDTH;
    parameter CELL_HEAD_START = CELL_TAIL_START + CELL_ADDR_WIDTH;
    parameter PORT_START = CELL_HEAD_START + CELL_ADDR_WIDTH;
    parameter LOCATION_START = PORT_START + PORT_NUM_WIDTH;

    parameter INVALID_CELL_ADDR = {CELL_ADDR_WIDTH{1'b1}};

    reg clk;
    reg rst_n;

    wire [PD_WIDTH-1:0] PD_in;
    reg PD_valid_in;
    wire PD_rd;

    wire [PD_WIDTH-1:0] PD_out;
    wire PD_valid_out;
    wire PD_drop;

    reg [CELL_DATA_WIDTH-1:0] cell_in = {(CELL_DATA_WIDTH/2){2'b10}};
    reg cell_valid_in;

    wire [CELL_DATA_WIDTH-1:0] cell_out;
    wire cell_write;
    wire cell_read;
    wire [PORT_NUM_WIDTH-1:0] cell_port;
    reg [CELL_ADDR_WIDTH-1:0] cell_write_addr;

    reg [CELL_SRAM_WIDTH-1:0] free_sram_cells;

    reg [PORT_NUM_WIDTH-1:0] port_in;
    reg [PKT_LEN_WIDTH-1:0] pkt_len_in;
    reg [CELL_NUM_WIDTH-1:0] cell_num_in;
    reg [CELL_ADDR_WIDTH-1:0] cell_head_in;
    reg [CELL_ADDR_WIDTH-1:0] cell_tail_in;

    assign PD_in = {port_in, cell_head_in, cell_tail_in, pkt_len_in, cell_num_in};

    wire location_out = PD_out[LOCATION_START];
    wire [PORT_NUM_WIDTH-1:0] port_out = PD_out[PORT_START+PORT_NUM_WIDTH-1:PORT_START];
    wire [CELL_ADDR_WIDTH-1:0] cell_head_out = PD_out[CELL_HEAD_START+CELL_ADDR_WIDTH-1:CELL_HEAD_START];
    wire [CELL_ADDR_WIDTH-1:0] cell_tail_out = PD_out[CELL_TAIL_START+CELL_ADDR_WIDTH-1:CELL_TAIL_START];
    wire [PKT_LEN_WIDTH-1:0] pkt_len_out = PD_out[PKT_LEN_START+PKT_LEN_WIDTH-1:PKT_LEN_START];
    wire [CELL_NUM_WIDTH-1:0] cell_num_out = PD_out[CELL_NUM_WIDTH-1:CELL_NUM_START]; 

    admission #(
        .PD_WIDTH(PD_WIDTH),
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .CELL_ADDR_WIDTH(CELL_ADDR_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .PKT_LEN_WIDTH(PKT_LEN_WIDTH),
        .PORT_NUM_WIDTH(PORT_NUM_WIDTH),
        .PORT_NUM(PORT_NUM),
        .CELL_SRAM_WIDTH(CELL_SRAM_WIDTH),
        .CELL_WBUFFER_WIDTH(CELL_WBUFFER_WIDTH),
        .CHANNEL_NUM(CHANNEL_NUM),
        .CHANNEL_NUM_WIDTH(CHANNEL_NUM_WIDTH)
    ) ad (
        .clk(clk),
        .rst_n(rst_n),
        .PD_in(PD_in),
        .PD_valid_in(PD_valid_in),
        .PD_rd(PD_rd),
        .PD_out(PD_out),
        .PD_valid_out(PD_valid_out),
        .PD_drop(PD_drop),
        .cell_in(cell_in),
        .cell_valid_in(cell_valid_in),
        .cell_out(cell_out),
        .cell_write(cell_write),
        .cell_read(cell_read),
        .cell_port(cell_port),
        .cell_write_addr(cell_write_addr),
        .free_sram_cells(free_sram_cells)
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
        cell_valid_in = 1;
        PD_valid_in = 1;
        pkt_len_in = 1024;
        cell_num_in = 4;
        port_in = 0;
        cell_head_in = INVALID_CELL_ADDR;
        cell_tail_in = INVALID_CELL_ADDR;
        cell_write_addr = 100;
        free_sram_cells = 16;

        #10
        PD_valid_in = 0;

        #10
        cell_write_addr = 101;
        free_sram_cells = 15;

        #10
        cell_write_addr = 102;
        free_sram_cells = 14;

        #10
        cell_valid_in = 0;
        cell_write_addr = 103;
        free_sram_cells = 13;

        #10
        cell_write_addr = 104;
        free_sram_cells = 12;

        #10
        PD_valid_in = 1;
        cell_valid_in = 1;
        port_in = 2;

        #20
        cell_write_addr = 200;
        free_sram_cells = 11;

        #10
        cell_write_addr = 201;
        free_sram_cells = 10;

        #10
        cell_write_addr = 202;
        free_sram_cells = 9;

        #10
        PD_valid_in = 0;
        cell_write_addr = 203;
        free_sram_cells = 8;

        #10
        cell_write_addr = 204;
        free_sram_cells = 7;

        #10
        cell_write_addr = 205;
        free_sram_cells = 6;

        #10
        cell_valid_in = 0;
        cell_write_addr = 206;
        free_sram_cells = 5;

        #10
        cell_write_addr = 207;
        free_sram_cells = 4;

        #10
        PD_valid_in = 1;
        cell_valid_in = 1;
        port_in = 3;

        #10
        PD_valid_in = 0;

        #30
        cell_valid_in = 0;

        #10
        PD_valid_in = 1;
        cell_valid_in = 1;

        #50
        PD_valid_in = 0;

        #30
        cell_valid_in = 0;

        #10
        PD_valid_in = 1;
        cell_valid_in = 1;
        port_in = 0;

        #10
        free_sram_cells = 5;

        #10
        free_sram_cells = 6;

        #10
        free_sram_cells = 7;

        #10

        #10
        PD_valid_in = 0;

        #10
        cell_write_addr = 400;

        #10
        cell_write_addr = 401;

        #10
        cell_write_addr = 402;
        cell_valid_in = 0;

        #10
        cell_write_addr = 403;

        #10
        PD_valid_in = 1;
        cell_valid_in = 1;

        #20
        cell_write_addr = 500;
        free_sram_cells = 6;

        #10
        cell_write_addr = 501;
        free_sram_cells = 5;

        #10
        cell_write_addr = 502;
        free_sram_cells = 4;

        #10
        cell_write_addr = 503;
        free_sram_cells = 3;
        PD_valid_in = 0;

        #30
        cell_valid_in = 0;

    end

endmodule
