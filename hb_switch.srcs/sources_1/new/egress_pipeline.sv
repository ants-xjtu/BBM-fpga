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
    parameter PORT_NUM_WIDTH = 4,
    parameter CELL_PREFETCH_ADDR_WIDTH = 8,
    parameter CELL_NUM_WIDTH = 10,
    parameter PKT_LEN_WIDTH = 14,
    localparam PREFETCH_BUFFER_SIZE = 1 << CELL_PREFETCH_ADDR_WIDTH,
    parameter CELL_DATA_WIDTH = 2048,
    parameter PD_WIDTH = 128,
    parameter PD_ID_WIDTH = 20,
    parameter TCQ = 1
)(
    // clock and reset
    input clk,
    input rst_n,
    // PD in
    input [PD_WIDTH-1:0] pd_in,
    input pd_valid_in,
    output reg pd_rd, // whether to read next PD
    // PD out
    output reg pd_valid_out,
    output [PD_ID_WIDTH-1:0] pd_id_out,
    // cell port
    input [CELL_DATA_WIDTH-1:0] cell_in,
    input cell_valid_in,
    input [PREFETCH_BUFFER_SIZE-1:0] cell_rdy_map, // whether cell is in prefetch buffer
    input [CELL_PREFETCH_ADDR_WIDTH-1:0] next_cell_read_addr, // next cell read addr
    input next_cell_read_addr_valid,
    output [CELL_PREFETCH_ADDR_WIDTH-1:0] cell_read_addr, // cell read addr of prefetch buffer
    output reg cell_read_en, // whether to read next cell
    output [CELL_DATA_WIDTH-1:0] cell_out,
    output cell_valid_out,
    // debug
    output [CELL_PREFETCH_ADDR_WIDTH-1:0] d_cell_head,
    output [CELL_PREFETCH_ADDR_WIDTH-1:0] d_cell_tail,
    output [5:0] d_cell_num,
    output [15:0] d_pkt_len,
    output d_addr_valid,
    output [1:0] d_state,
    output [PORT_NUM_WIDTH-1:0] d_cnt
    );

    parameter IDLE = 2'b00;
    parameter READ = 2'b01;
    parameter SEND = 2'b10;

    parameter CELL_NUM_START = 0;
    parameter PKT_LEN_START = CELL_NUM_START + CELL_NUM_WIDTH;
    parameter PORT_START = PKT_LEN_START + PKT_LEN_WIDTH;
    parameter PD_ID_START = PORT_START + PORT_NUM_WIDTH;
    parameter CELL_TAIL_START = PD_ID_START + PD_ID_WIDTH;
    parameter CELL_HEAD_START = CELL_TAIL_START + CELL_PREFETCH_ADDR_WIDTH;

    reg [1:0] state;
    reg [PORT_NUM_WIDTH-1:0] cnt;
    reg [CELL_PREFETCH_ADDR_WIDTH-1:0] next_cell_addr; // store next cell address
    reg addr_valid; // whether next addr stored is valid
    reg last_cell;

    assign d_state = state;
    assign d_cnt = cnt;

    wire [CELL_NUM_WIDTH-1:0] cell_num = pd_in[CELL_NUM_START+CELL_NUM_WIDTH-1:CELL_NUM_START];
    wire [PKT_LEN_WIDTH-1:0] pkt_len = pd_in[PKT_LEN_START+PKT_LEN_WIDTH-1:PKT_LEN_START];
    wire [CELL_PREFETCH_ADDR_WIDTH-1:0] cell_tail_addr = pd_in[CELL_TAIL_START+CELL_PREFETCH_ADDR_WIDTH-1:CELL_TAIL_START];
    wire [CELL_PREFETCH_ADDR_WIDTH-1:0] cell_head_addr = pd_in[CELL_HEAD_START+CELL_PREFETCH_ADDR_WIDTH-1:CELL_HEAD_START];

    assign pd_id_out = pd_in[PD_ID_START+PD_ID_WIDTH-1:PD_ID_START];

    // output
    assign cell_valid_out = cell_valid_in;
    assign cell_out = cell_in;
    assign cell_read_addr = next_cell_addr;

    always @(*) begin
        if (cell_rdy_map[cell_read_addr] && (state == READ)) begin
            cell_read_en = 1;
            if (last_cell) begin
                pd_rd = 1;
                pd_valid_out = 1;
            end
        end
        else begin
            cell_read_en = 0;
            pd_rd = 0;
            pd_valid_out = 0;
        end
    end

    assign d_addr_valid = addr_valid;

    always @(posedge clk) begin
        if (~rst_n) begin
            cnt <= #TCQ 0;
            addr_valid <= #TCQ 0;
            pd_rd <= #TCQ 0;
            cell_read_en <= #TCQ 0;
            pd_valid_out <= #TCQ 0;
        end
        else begin
            if (cnt == PORT_NUM - 1) begin
               cnt <= #TCQ 0; 
            end
            else begin
                cnt <= #TCQ cnt + 1;
            end
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            state <= #TCQ IDLE;
        end
        else begin
            if (next_cell_read_addr_valid && addr_valid == 1) begin
                next_cell_addr <= #TCQ next_cell_read_addr;
            end
            else if (addr_valid == 0 && pd_valid_in) begin
                next_cell_addr <= #TCQ cell_head_addr;
                addr_valid <= #TCQ 1;
            end
            case (state)
                IDLE: begin
                    if (cnt == PORT_ID) begin
                        if (pd_valid_in) begin
                            state <= #TCQ READ;
                            if (cell_head_addr == cell_tail_addr) begin
                                // pd_rd <= #TCQ 1;
                                // pd_valid_out <= #TCQ 1;
                                last_cell <= #TCQ 1;
                            end
                        end
                    end
                end
                READ: begin
                    last_cell <= #TCQ 0;
                    // pd_rd <= #TCQ 0;
                    // pd_valid_out <= #TCQ 0;
                    if (pd_rd) begin
                        addr_valid <= #TCQ 0;
                    end
                    if (PORT_NUM > 1) begin
                        state <= #TCQ SEND;
                    end
                    else begin // case for one port
                        if (addr_valid || pd_valid_in) begin
                            state <= #TCQ READ;
                            if (next_cell_addr == cell_tail_addr) begin
                                // pd_rd <= #TCQ 1;
                                // pd_valid_out <= #TCQ 1;
                                last_cell <= #TCQ 1;
                            end
                        end
                        else begin
                            state <= #TCQ IDLE;
                        end
                    end
                end
                SEND: begin
                    if (cnt == PORT_ID) begin
                        if (addr_valid || pd_valid_in) begin
                            state <= #TCQ READ;
                            if (next_cell_addr == cell_tail_addr) begin
                                // pd_rd <= #TCQ 1;
                                // pd_valid_out <= #TCQ 1;
                                last_cell <= #TCQ 1;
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
