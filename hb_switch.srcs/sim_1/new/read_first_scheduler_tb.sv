`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07/28/2025 10:35:28 PM
// Design Name: 
// Module Name: read_first_scheduler_tb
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


module read_first_scheduler_tb(

    );

    parameter CELL_WBUFFER_ADDR_WIDTH = 6;
    parameter PD_ID_WIDTH = 20;

    localparam READ_REQ_WIDTH = CELL_WBUFFER_ADDR_WIDTH + PD_ID_WIDTH;
    localparam WRITE_REQ_WIDTH = CELL_WBUFFER_ADDR_WIDTH;
    localparam WBUFFER_SIZE = 1 << CELL_WBUFFER_ADDR_WIDTH;

    // clock and reset
    reg clk;
    reg rst_n;
    // read req
    wire [READ_REQ_WIDTH-1:0] read_req_in;
    reg read_req_valid;
    wire read_req_rd;
    // write req
    reg [WRITE_REQ_WIDTH-1:0] write_req_in;
    reg write_req_valid;
    wire write_req_rd;
    // req out
    wire [CELL_WBUFFER_ADDR_WIDTH-1:0] wbuffer_addr;
    wire wbuffer_addr_valid;
    wire is_read_req;
    reg req_out_rd;
    // map
    reg wbuffer_valid_map [0:WBUFFER_SIZE-1];
    reg [PD_ID_WIDTH-1:0] wbuffer_pd_id_map [0:WBUFFER_SIZE-1];

    reg [CELL_WBUFFER_ADDR_WIDTH-1:0] read_req_wbuffer_addr;
    reg [PD_ID_WIDTH-1:0] read_req_pd_id;

    assign read_req_in = {read_req_wbuffer_addr, read_req_pd_id};

    read_first_scheduler #(
        .CELL_WBUFFER_ADDR_WIDTH(CELL_WBUFFER_ADDR_WIDTH),
        .PD_ID_WIDTH(PD_ID_WIDTH)
    ) read_first_scheduler_i (
        .clk(clk),
        .rst_n(rst_n),
        .read_req_in(read_req_in),
        .read_req_valid(read_req_valid),
        .read_req_rd(read_req_rd),
        .write_req_in(write_req_in),
        .write_req_valid(write_req_valid),
        .write_req_rd(write_req_rd),
        .wbuffer_addr(wbuffer_addr),
        .wbuffer_addr_valid(wbuffer_addr_valid),
        .is_read_req(is_read_req),
        .req_out_rd(req_out_rd),
        .wbuffer_valid_map(wbuffer_valid_map),
        .wbuffer_pd_id_map(wbuffer_pd_id_map)
    );

    always begin
        clk = 1;
        #5;
        clk = 0;
        #5;
    end

    integer i;
    initial begin
        rst_n = 0;
        read_req_valid = 0;
        write_req_valid = 0;
        req_out_rd = 0;
        for (i = 0; i < WBUFFER_SIZE; i++) begin
            wbuffer_valid_map[i] = 0;
            wbuffer_pd_id_map[i] = 0;
        end

        #11
        req_out_rd = 1;
        rst_n = 1;
        wbuffer_valid_map[0] = 1;
        wbuffer_pd_id_map[0] = 1024;
        write_req_in = 0;
        write_req_valid = 1;

        #10
        wbuffer_valid_map[2] = 1;
        wbuffer_pd_id_map[2] = 1024;
        write_req_in = 2;
        write_req_valid = 1;

        #10
        wbuffer_valid_map[4] = 1;
        wbuffer_pd_id_map[4] = 1024;
        write_req_in = 4;
        write_req_valid = 1;

        #10
        wbuffer_valid_map[8] = 1;
        wbuffer_pd_id_map[8] = 1024;
        write_req_in = 8;
        write_req_valid = 1;
        req_out_rd = 0;

        #10

        #10

        #10
        req_out_rd = 1;

        #10
        req_out_rd = 0;
        write_req_in = 0;

        #30
        req_out_rd = 1;

    end

endmodule
