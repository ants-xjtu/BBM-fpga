`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07/09/2025 05:25:26 PM
// Design Name: 
// Module Name: prefetch_request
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


module prefetch_request # (
    parameter PD_WIDTH = 128,
    parameter CELL_ADDR_WIDTH = 12,
    parameter ID_WIDTH = 64,
    parameter CELL_NUM_WIDTH = 6,
    parameter PKT_LEN_WIDTH = 16,
    parameter PORT_NUM_WIDTH = 4,
    parameter TCQ = 1
)(
    // clk and reset
    input clk,
    input rst_n,
    // PD in
    input [PD_WIDTH-1:0] PD_in,
    input PD_valid_in,
    output reg PD_rd, // whether to read next PD
    // PD out
    output reg [PD_WIDTH-1:0] PD_out,
    output reg PD_valid_out,
    // read request out
    output [CELL_ADDR_WIDTH-1:0] cell_read_addr,
    output reg cell_read,
    output [CELL_ADDR_WIDTH-1:0] cell_write_addr,
    output [ID_WIDTH-1:0] cell_id,
    output reg location,
    // memery alloc port
    input [CELL_ADDR_WIDTH-1:0] next_write_addr, // next cell write addr of prefetch buffer
    input [CELL_ADDR_WIDTH-1:0] next_read_addr, // next cell read addr of on-chip shared buffer
    output reg alloc // whether allocate one cell room
    );

    parameter IDLE = 2'b00;
    parameter PD_FIRST = 2'b01;
    parameter PD_LAST = 2'b10;
    parameter PD_MID = 2'b11;

    parameter CELL_NUM_START = 0;
    parameter PKT_LEN_START = CELL_NUM_START + CELL_NUM_WIDTH;
    parameter CELL_TAIL_START = PKT_LEN_START + PKT_LEN_WIDTH;
    parameter CELL_HEAD_START = CELL_TAIL_START + CELL_ADDR_WIDTH;
    parameter PORT_START = CELL_HEAD_START + CELL_ADDR_WIDTH;
    parameter LOCATION_START = PORT_START + PORT_NUM_WIDTH;

    reg [ID_WIDTH-1:0] id_gen; // id generator
    reg [1:0] state;
    reg [PD_WIDTH-1:0] PD; // registered PD 
    reg [CELL_NUM_WIDTH-1:0] cnt;

    wire [CELL_NUM_WIDTH-1:0] cell_num = PD[CELL_NUM_WIDTH-1:CELL_NUM_START];
    wire [PKT_LEN_WIDTH-1:0] pkt_len = PD[PKT_LEN_START+PKT_LEN_WIDTH-1:PKT_LEN_START];
    wire [CELL_ADDR_WIDTH-1:0] cell_read_tail = PD[CELL_TAIL_START+CELL_ADDR_WIDTH-1:CELL_TAIL_START];
    wire [CELL_ADDR_WIDTH-1:0] cell_read_head = PD[CELL_HEAD_START+CELL_ADDR_WIDTH-1:CELL_HEAD_START];
    wire [PORT_NUM_WIDTH-1:0] port = PD[PORT_START+PORT_NUM_WIDTH-1:PORT_START];

    reg [CELL_ADDR_WIDTH-1:0] cell_write_head;
    reg [CELL_ADDR_WIDTH-1:0] cell_write_tail;

    assign cell_read_addr = (state == PD_FIRST) ? cell_read_head : next_read_addr;
    assign cell_id = id_gen;
    assign cell_write_addr = next_write_addr;

    always @(posedge clk) begin
        if (~rst_n) begin
            id_gen <= #TCQ 0;
            state <= #TCQ IDLE;
            PD_rd <= #TCQ 1;
            cell_read <= #TCQ 0;
            cnt <= #TCQ 0;
            PD_valid_out <= #TCQ 0;
        end
        else begin
            PD_valid_out <= #TCQ 0;
            case (state) 
                IDLE: begin
                    if (PD_valid_in) begin
                        state <= #TCQ PD_FIRST;
                        alloc <= #TCQ 1;
                        PD <= #TCQ PD_in;
                        cell_read <= #TCQ 1;
                        id_gen <= #TCQ id_gen + 1;
                        cnt <= #TCQ 1;
                        location <= #TCQ PD_in[LOCATION_START];
                        if (PD_in[CELL_NUM_START + CELL_NUM_WIDTH - 1:0] == 1) begin
                            PD_rd <= #TCQ 1;
                        end
                        else begin
                            PD_rd <= #TCQ 0;
                        end
                    end
                end
                PD_FIRST: begin
                    cnt <= #TCQ cnt + 1;
                    cell_write_head <= #TCQ next_write_addr; // update head address
                    state <= #TCQ PD_MID;
                    if (cell_num == 2) begin
                        location <= #TCQ PD[LOCATION_START];
                        state <= #TCQ PD_LAST;
                        PD_rd <= #TCQ 1;
                        id_gen <= #TCQ id_gen + 1;
                    end
                    else if (cell_num > 2) begin
                        location <= #TCQ PD[LOCATION_START];
                        state <= #TCQ PD_MID;
                        id_gen <= #TCQ id_gen + 1;
                    end
                    else begin
                        // cell_write_tail <= #TCQ next_write_addr;
                        PD_valid_out <= #TCQ 1;
                        PD_out <= #TCQ {location, port, next_write_addr, next_write_addr, pkt_len, cell_num};
                        if (PD_valid_in) begin
                            state <= #TCQ PD_FIRST;
                            PD <= #TCQ PD_in;
                            cnt <= #TCQ 1;
                            id_gen <= #TCQ id_gen + 1;
                            PD_rd <= #TCQ 0;
                            location <= #TCQ PD_in[LOCATION_START];
                        end
                        else begin
                            state <= #TCQ IDLE;
                            cell_read <= #TCQ 0;
                            alloc <= #TCQ 0;
                            cnt <= #TCQ 0;
                        end
                    end                                    
                end
                PD_MID: begin
                    location <= #TCQ PD[LOCATION_START];
                    cnt <= #TCQ cnt + 1;
                    id_gen <= #TCQ id_gen + 1;
                    if (cnt == cell_num - 1) begin
                        state <= #TCQ PD_LAST;
                        PD_rd <= #TCQ 1;
                    end
                end
                PD_LAST: begin
                    // cell_write_tail <= #TCQ next_write_addr; // update tail address
                    PD_valid_out <= #TCQ 1;
                    PD_out <= #TCQ {location, port, cell_write_head, next_write_addr, pkt_len, cell_num};
                    if (PD_valid_in) begin
                        location <= #TCQ PD_in[LOCATION_START];
                        state <= #TCQ PD_FIRST;
                        PD <= #TCQ PD_in;
                        cnt <= #TCQ 1;
                        id_gen <= #TCQ id_gen + 1;
                        PD_rd <= #TCQ 0;
                    end
                    else begin
                        state <= #TCQ IDLE;
                        cell_read <= #TCQ 0;
                        alloc <= #TCQ 0;
                        cnt <= #TCQ 0;
                    end
                end
            endcase
        end
    end


endmodule
