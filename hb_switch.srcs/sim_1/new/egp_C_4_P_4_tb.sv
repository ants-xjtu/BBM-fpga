`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07/25/2025 10:53:58 PM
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
    parameter PORT_NUM_WIDTH = 4;
    parameter CELL_PREFETCH_ADDR_WIDTH = 8;
    parameter PD_ID_WIDTH = 20;
    parameter CELL_DATA_WIDTH = 2048;
    parameter PD_WIDTH = 128;
    parameter CELL_NUM_WIDTH = 10;
    parameter PKT_LEN_WIDTH = 14;

    parameter INVALID_CELL_ADDR = {CELL_PREFETCH_ADDR_WIDTH{1'bx}};
    parameter PREFETCH_BUFFER_SIZE = 1 << CELL_PREFETCH_ADDR_WIDTH;

    reg clk;
    reg rst_n;
    
    reg pd_valid_in;
    wire [PD_WIDTH-1:0] pd_in;
    wire pd_rd;

    reg [PREFETCH_BUFFER_SIZE-1:0] cell_rdy_map;
    reg cell_valid_in;
    reg [CELL_PREFETCH_ADDR_WIDTH-1:0] next_cell_read_addr;
    reg next_cell_read_addr_valid;
    wire [CELL_PREFETCH_ADDR_WIDTH-1:0] cell_read_addr;
    wire cell_read_en;
    wire cell_valid_out;
    wire [PD_ID_WIDTH-1:0] pd_id_out;
    reg [PD_ID_WIDTH-1:0] pd_id_in;
    wire pd_valid_out;

    reg [CELL_NUM_WIDTH-1:0] cell_num = 4;
    reg [PKT_LEN_WIDTH-1:0] pkt_len = 1024;
    reg [CELL_PREFETCH_ADDR_WIDTH-1:0] cell_head_addr = 0;
    reg [CELL_PREFETCH_ADDR_WIDTH-1:0] cell_tail_addr = 3;
    reg [PORT_NUM_WIDTH-1:0] port = PORT_ID;

    assign pd_in = {cell_head_addr, cell_tail_addr, pd_id_in, port, pkt_len, cell_num};

    wire [CELL_PREFETCH_ADDR_WIDTH-1:0] d_cell_head;
    wire [CELL_PREFETCH_ADDR_WIDTH-1:0] d_cell_tail;
    wire [CELL_NUM_WIDTH-1:0] d_cell_num;
    wire [PKT_LEN_WIDTH-1:0] d_pkt_len;
    wire d_addr_valid;
    wire [1:0] d_state;
    wire [PORT_NUM_WIDTH-1:0] d_cnt;

    egress_pipeline #(
        .PORT_ID(PORT_ID),
        .PORT_NUM(PORT_NUM),
        .PORT_NUM_WIDTH(PORT_NUM_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .PKT_LEN_WIDTH(PKT_LEN_WIDTH),
        .CELL_PREFETCH_ADDR_WIDTH(CELL_PREFETCH_ADDR_WIDTH),
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .PD_ID_WIDTH(PD_ID_WIDTH),
        .PD_WIDTH(PD_WIDTH)
    ) egress_pipeline_i (
        .clk(clk),
        .rst_n(rst_n),
        .pd_in(pd_in),
        .pd_valid_in(pd_valid_in),
        .pd_rd(pd_rd),
        .pd_id_out(pd_id_out),
        .pd_valid_out(pd_valid_out),
        .cell_valid_in(cell_valid_in),
        .cell_rdy_map(cell_rdy_map),
        .next_cell_read_addr(next_cell_read_addr),
        .next_cell_read_addr_valid(next_cell_read_addr_valid),
        .cell_read_addr(cell_read_addr),
        .cell_read_en(cell_read_en),
        .cell_valid_out(cell_valid_out),
        .d_addr_valid(d_addr_valid),
        .d_state(d_state),
        .d_cnt(d_cnt)
    );

    always begin
        clk = 1'b1;
        #5;
        clk = 1'b0;
        #5;
    end

    initial begin
        rst_n = 0;
        cell_rdy_map = 0;
        pd_id_in = 1000;
        #11;
        // first pd
        rst_n = 1;
        cell_valid_in = 0;
        next_cell_read_addr_valid = 0;
        pd_valid_in = 1;

        #20
        cell_rdy_map[0] = 1;

        #10
        cell_rdy_map[1] = 1;

        #10;
        cell_rdy_map[2] = 1;
        cell_rdy_map[0] = 0;
        cell_valid_in = 1;
        next_cell_read_addr_valid = 1;
        next_cell_read_addr = 1;
        #10;
        cell_rdy_map[3] = 1;
        cell_valid_in = 0;
        next_cell_read_addr_valid = 0;
        next_cell_read_addr = INVALID_CELL_ADDR;
        #30;
        cell_rdy_map[1] = 0;
        cell_valid_in = 1;
        next_cell_read_addr_valid = 1;
        next_cell_read_addr = 2;
        #10;
        cell_valid_in = 0;
        next_cell_read_addr_valid = 0;
        next_cell_read_addr = INVALID_CELL_ADDR;
        #30;
        cell_rdy_map[2] = 0;
        cell_valid_in = 1;
        next_cell_read_addr_valid = 1;
        next_cell_read_addr = 3;
        #10;
        cell_valid_in = 0;
        next_cell_read_addr_valid = 0;
        next_cell_read_addr = INVALID_CELL_ADDR;
        
        // second pd
        #30
        cell_rdy_map[3] = 0;
        next_cell_read_addr_valid = 1;
        cell_valid_in = 1;
        pd_valid_in = 0;
        #10
        next_cell_read_addr_valid = 0;      
        cell_valid_in = 0;
        #30;
        cell_head_addr = 4;
        cell_tail_addr = 7;
        pd_id_in += 1;
        pd_valid_in = 1;
        cell_rdy_map[4] = 1;
        #10;
        cell_rdy_map[5] = 1;
        #10;
        cell_rdy_map[6] = 1;
        #10;
        cell_rdy_map[7] = 1;
        #10;
        cell_valid_in = 1;
        next_cell_read_addr_valid = 1;
        next_cell_read_addr = 5;
        cell_rdy_map[4] = 0;
        #10;
        cell_valid_in = 0;
        next_cell_read_addr_valid = 0;
        next_cell_read_addr = INVALID_CELL_ADDR;
        #30;
        cell_rdy_map[5] = 0;
        cell_valid_in = 1;
        next_cell_read_addr_valid = 1;
        next_cell_read_addr = 6;
        #10;
        cell_valid_in = 0;
        next_cell_read_addr_valid = 0;
        next_cell_read_addr = INVALID_CELL_ADDR;
        #30;
        cell_rdy_map[6] = 0;
        cell_valid_in = 1;
        next_cell_read_addr_valid = 1;
        next_cell_read_addr = 7;
        #10;
        cell_valid_in = 0;
        next_cell_read_addr_valid = 0;
        next_cell_read_addr = INVALID_CELL_ADDR;

        // third pd
        #30;
        cell_rdy_map[7] = 0;
        cell_valid_in = 1;
        next_cell_read_addr_valid = 1;
        pd_id_in = pd_id_in + 1;
        cell_head_addr = 8;
        cell_tail_addr = 11;
        #10;
        cell_valid_in = 0;
        next_cell_read_addr_valid = 0;
        #30;
        cell_rdy_map[8] = 1;
        #10;
        cell_rdy_map[9] = 1;
        #10
        cell_rdy_map[10] = 1;
        #10
        cell_rdy_map[11] = 1;
        #10;
        cell_rdy_map[8] = 0;
        cell_valid_in = 1;
        next_cell_read_addr_valid = 1;
        next_cell_read_addr = 9;
        #10;
        cell_valid_in = 0;
        next_cell_read_addr_valid = 0;
        next_cell_read_addr = INVALID_CELL_ADDR;
        #30;
        cell_rdy_map[9] = 0;
        cell_valid_in = 1;
        next_cell_read_addr_valid = 1;
        next_cell_read_addr = 10;
        #10;
        cell_valid_in = 0;
        next_cell_read_addr_valid = 0;
        next_cell_read_addr = INVALID_CELL_ADDR;
        #30;
        cell_rdy_map[10] = 0;
        cell_valid_in = 1;
        next_cell_read_addr_valid = 1;
        next_cell_read_addr = 11;
        #10
        cell_valid_in = 0;
        next_cell_read_addr_valid = 0;
        next_cell_read_addr = INVALID_CELL_ADDR;
        
        // fourth pd
        #30
        cell_rdy_map[11] = 0;
        cell_valid_in = 1;
        next_cell_read_addr_valid = 1;
        cell_head_addr = 12;
        cell_tail_addr = 15;
        pd_id_in = pd_id_in + 1;
        cell_rdy_map[12] = 1;
        #10
        cell_rdy_map[13] = 1;
        cell_valid_in = 0;
        next_cell_read_addr_valid = 0;
        #10
        cell_rdy_map[14] = 1;
        #20
        cell_rdy_map[12] = 0;
        cell_valid_in = 1;
        next_cell_read_addr_valid = 1;
        next_cell_read_addr = 13;
        #10
        cell_valid_in = 0;
        next_cell_read_addr_valid = 0;
        next_cell_read_addr = INVALID_CELL_ADDR;
        #30
        cell_rdy_map[13] = 0;
        cell_valid_in = 1;
        next_cell_read_addr_valid = 1;
        next_cell_read_addr = 14;
        #10
        cell_valid_in = 0;
        next_cell_read_addr_valid = 0;
        next_cell_read_addr = INVALID_CELL_ADDR;
        #30
        cell_rdy_map[14] = 0;
        cell_valid_in = 1;
        next_cell_read_addr_valid = 1;
        next_cell_read_addr = 15;
        #10
        cell_valid_in = 0;
        next_cell_read_addr_valid = 0;
        next_cell_read_addr = INVALID_CELL_ADDR;
        #30
        cell_rdy_map[15] = 1;
        #10
        cell_valid_in = 0;
        #30
        cell_rdy_map[15] = 0;
        cell_valid_in = 1;
        next_cell_read_addr_valid = 1;
        pd_valid_in = 0;
        #10
        cell_valid_in = 0;
        next_cell_read_addr_valid = 0;
        next_cell_read_addr = INVALID_CELL_ADDR;


    end

endmodule
