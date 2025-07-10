`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07/10/2025 01:38:51 PM
// Design Name: 
// Module Name: prefetch_request_C_4_tb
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


module prefetch_request_C_4_tb(

    );

    parameter PD_WIDTH = 128;
    parameter CELL_ADDR_WIDTH = 20;
    parameter ID_WIDTH = 64;
    parameter CELL_NUM_WIDTH = 6;
    parameter PKT_LEN_WIDTH = 16;
    parameter PORT_NUM_WIDTH = 4;

    parameter CELL_NUM_START = 0;
    parameter PKT_LEN_START = CELL_NUM_START + CELL_NUM_WIDTH;
    parameter CELL_TAIL_START = PKT_LEN_START + PKT_LEN_WIDTH;
    parameter CELL_HEAD_START = CELL_TAIL_START + CELL_ADDR_WIDTH;
    parameter PORT_START = CELL_HEAD_START + CELL_ADDR_WIDTH;
    parameter LOCATION_START = PORT_START + PORT_NUM_WIDTH;

    // location
    parameter SRAM = 1'b0;
    parameter DRAM = 1'b1;

    reg clk;
    reg rst_n;
    
    reg PD_valid_in;
    wire [PD_WIDTH-1:0] PD_in;
    wire PD_rd;

    wire [PD_WIDTH-1:0] PD_out;
    wire PD_valid_out;

    wire [CELL_ADDR_WIDTH-1:0] cell_read_addr;
    wire [CELL_ADDR_WIDTH-1:0] cell_write_addr;
    wire cell_read;
    wire [ID_WIDTH-1:0] cell_id;
    wire location;

    reg [CELL_ADDR_WIDTH-1:0] next_read_addr;
    reg [CELL_ADDR_WIDTH-1:0] next_write_addr;
    wire alloc;

    reg location_in;
    reg [PORT_NUM_WIDTH-1:0] port_in;
    reg [CELL_ADDR_WIDTH-1:0] cell_head_in;
    reg [CELL_ADDR_WIDTH-1:0] cell_tail_in;
    reg [PKT_LEN_WIDTH-1:0] pkt_len_in;
    reg [CELL_NUM_WIDTH-1:0] cell_num_in; 

    assign PD_in = {location_in, port_in, cell_head_in, cell_tail_in, pkt_len_in, cell_num_in};

    wire location_out = PD_out[LOCATION_START];
    wire [PORT_NUM_WIDTH-1:0] port_out = PD_out[PORT_START+PORT_NUM_WIDTH-1:PORT_START];
    wire [CELL_ADDR_WIDTH-1:0] cell_head_out = PD_out[CELL_HEAD_START+CELL_ADDR_WIDTH-1:CELL_HEAD_START];
    wire [CELL_ADDR_WIDTH-1:0] cell_tail_out = PD_out[CELL_TAIL_START+CELL_ADDR_WIDTH-1:CELL_TAIL_START];
    wire [PKT_LEN_WIDTH-1:0] pkt_len_out = PD_out[PKT_LEN_START+PKT_LEN_WIDTH-1:PKT_LEN_START];
    wire [CELL_NUM_WIDTH-1:0] cell_num_out = PD_out[CELL_NUM_WIDTH-1:CELL_NUM_START]; 

    prefetch_request #(
        .PD_WIDTH(PD_WIDTH),
        .CELL_ADDR_WIDTH(CELL_ADDR_WIDTH),
        .ID_WIDTH(ID_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .PKT_LEN_WIDTH(PKT_LEN_WIDTH),
        .PORT_NUM_WIDTH(PORT_NUM_WIDTH)
    ) pr (
        .clk(clk),
        .rst_n(rst_n),
        .PD_in(PD_in),
        .PD_valid_in(PD_valid_in),
        .PD_rd(PD_rd),
        .PD_out(PD_out),
        .PD_valid_out(PD_valid_out),
        .cell_read_addr(cell_read_addr),
        .cell_read(cell_read),
        .cell_write_addr(cell_write_addr),
        .cell_id(cell_id),
        .location(location),
        .next_read_addr(next_read_addr),
        .next_write_addr(next_write_addr),
        .alloc(alloc)
    );

    always begin
        clk = 1'b1;
        #5;
        clk = 1'b0;
        #5;
    end

    initial begin
        rst_n = 0;
        #11
        rst_n = 1;
        PD_valid_in = 1;
        cell_num_in = 4;
        pkt_len_in = 1024;
        port_in = 2;
        cell_head_in = 0;
        cell_tail_in = 3;
        location_in = SRAM;
        next_write_addr = 100;

        #10
        PD_valid_in = 0;

        #10;
        next_write_addr = 101;
        next_read_addr = 1;

        #10;
        next_write_addr = 102;
        next_read_addr = 2;

        #10;
        next_write_addr = 103;
        next_read_addr = 3;

        #10;
        next_write_addr = 104;

        #10;
        PD_valid_in = 1;
        port_in = 4;
        cell_head_in = 4;
        cell_tail_in = 7;
        
        #10;
        location_in = DRAM;
        cell_head_in = 8;
        cell_tail_in = 11;

        #10;
        next_write_addr = 105;
        next_read_addr = 5;

        #10;
        next_write_addr = 106;
        next_read_addr = 6;

        #10;
        next_write_addr = 107;
        next_read_addr = 7;

        #10;
        PD_valid_in = 0;
        next_write_addr = 200;

        #10
        next_write_addr = 201;
        next_read_addr = 9;

        #10
        next_write_addr = 202;
        next_read_addr = 10;
        
        #10
        next_write_addr = 203;
        next_read_addr = 11;

        #11
        next_write_addr = 204;

    end

endmodule
