`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07/24/2025 05:19:50 PM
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
    parameter CELL_PREFETCH_ADDR_WIDTH = 8,
    localparam PREFETCH_BUFFER_SIZE = 1 << CELL_PREFETCH_ADDR_WIDTH,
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
    output reg PD_rd, // whether to read next PD
    // cell port
    input [CELL_DATA_WIDTH-1:0] cell_in,
    input cell_valid_in,
    input [PREFETCH_BUFFER_SIZE-1:0] cell_rdy_map, // whether cell is in prefetch buffer
    input [CELL_PREFETCH_ADDR_WIDTH-1:0] next_cell_addr,
    input next_cell_addr_valid,
    output [CELL_PREFETCH_ADDR_WIDTH-1:0] cell_addr,
    output reg cell_read, // whether to read next cell
    output [CELL_DATA_WIDTH-1:0] cell_out,
    output cell_valid_out,
    // debug
    output [CELL_PREFETCH_ADDR_WIDTH-1:0] d_cell_head,
    output [CELL_PREFETCH_ADDR_WIDTH-1:0] d_cell_tail,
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
    parameter INVALID_CELL_ADDR = {{CELL_PREFETCH_ADDR_WIDTH}{1'b1}};

    parameter CELL_NUM_START = 0;
    parameter PKT_LEN_START = CELL_NUM_START + CELL_NUM_WIDTH;
    parameter PORT_START = PKT_LEN_START + PKT_LEN_WIDTH;
    parameter CELL_TAIL_START = PORT_START + CELL_PREFETCH_ADDR_WIDTH;
    parameter CELL_HEAD_START = CELL_TAIL_START + CELL_PREFETCH_ADDR_WIDTH;

    reg [1:0] state;
    reg [PORT_WIDTH-1:0] cnt;
    reg new_PD;
    reg [CELL_PREFETCH_ADDR_WIDTH-1:0] next_addr; // store next cell address
    reg addr_valid;

    wire [CELL_NUM_WIDTH-1:0] cell_num = PD_in[CELL_NUM_START+CELL_NUM_WIDTH-1:CELL_NUM_START];
    wire [PKT_LEN_WIDTH-1:0] pkt_len = PD_in[PKT_LEN_START+PKT_LEN_WIDTH-1:PKT_LEN_START];
    wire [CELL_PREFETCH_ADDR_WIDTH-1:0] cell_tail = PD_in[CELL_TAIL_START+CELL_PREFETCH_ADDR_WIDTH-1:CELL_TAIL_START];
    wire [CELL_PREFETCH_ADDR_WIDTH-1:0] cell_head = PD_in[CELL_HEAD_START+CELL_PREFETCH_ADDR_WIDTH-1:CELL_HEAD_START];

    // output
    assign cell_valid_out = cell_valid_in;
    assign cell_out = cell_in;
    assign cell_addr = (PORT_NUM > 1) ? next_addr : ((next_cell_addr_valid) ? next_cell_addr : cell_head);

    always @(*) begin
        if (cell_rdy_map[cell_addr] && (state == READ)) begin
            cell_read = 1;
        end
        else begin
            cell_read = 0;
        end
    end

    assign d_addr_valid = addr_valid;

    always @(posedge clk) begin
        if (~rst_n) begin
            cnt <= #TCQ 0;
            addr_valid <= #TCQ 0;
            PD_rd <= #TCQ 0;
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
                        if (PD_valid_in) begin
                            state <= #TCQ READ;
                            if (cell_head == cell_tail) begin
                                PD_rd <= #TCQ 1;
                            end
                        end
                    end
                end
                READ: begin
                    if (PD_rd) begin
                        addr_valid <= #TCQ 0;
                    end
                    if (PORT_NUM > 1) begin
                        state <= #TCQ SEND;
                        PD_rd <= #TCQ 0;
                    end
                    else begin // case for one port
                        if (addr_valid || PD_valid_in) begin
                            state <= #TCQ READ;
                            if (cell_addr == cell_tail) begin
                                PD_rd <= #TCQ 1;
                            end
                        end
                        else begin
                            state <= #TCQ IDLE;
                        end
                    end
                end
                SEND: begin
                    if (cnt == PORT_ID) begin
                        if (addr_valid || PD_valid_in) begin
                            state <= #TCQ READ;
                            if (cell_addr == cell_tail) begin
                                PD_rd <= #TCQ 1;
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
