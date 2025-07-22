`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07/12/2025 01:00:55 PM
// Design Name: 
// Module Name: admission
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


module admission #(
    parameter PD_WIDTH = 128,
    parameter CELL_DATA_WIDTH = 2048,
    parameter CELL_ADDR_WIDTH = 20,
    parameter CELL_NUM_WIDTH = 6,
    parameter PKT_LEN_WIDTH = 16,
    parameter PORT_NUM_WIDTH = 4,
    parameter PORT_NUM = 4,
    parameter CELL_SRAM_WIDTH = 20,
    parameter CELL_WBUFFER_WIDTH = 10,
    parameter CHANNEL_NUM = 4,
    parameter CHANNEL_NUM_WIDTH = 4,
    parameter TCQ = 1
)(
    input clk,
    input rst_n,
    // PD in
    input [PD_WIDTH-1:0] PD_in,
    input PD_valid_in,
    output reg PD_rd,
    // PD out
    output reg [PD_WIDTH-1:0] PD_out,
    output reg PD_valid_out,
    output reg PD_drop,
    output reg PD_port,
    // cell in
    input [CELL_DATA_WIDTH-1:0] cell_in,
    input cell_valid_in,
    // cell out
    output [CELL_DATA_WIDTH-1:0] cell_out,
    output reg cell_write,
    output reg cell_read,
    output reg [PORT_NUM_WIDTH-1:0] cell_port,
    input [CELL_ADDR_WIDTH-1:0] cell_write_addr,
    // counters
    input [CELL_SRAM_WIDTH-1:0] free_sram_cells,
    input [CELL_SRAM_WIDTH-1:0] queue_len [0:PORT_NUM-1],
    input [CELL_WBUFFER_WIDTH-1:0] free_wbuffer_cells [0:CHANNEL_NUM_WIDTH-1]
    );

    parameter CELL_NUM_START = 0;
    parameter PKT_LEN_START = CELL_NUM_START + CELL_NUM_WIDTH;
    parameter CELL_TAIL_START = PKT_LEN_START + PKT_LEN_WIDTH;
    parameter CELL_HEAD_START = CELL_TAIL_START + CELL_ADDR_WIDTH;
    parameter PORT_START = CELL_HEAD_START + CELL_ADDR_WIDTH;
    parameter LOCATION_START = PORT_START + PORT_NUM_WIDTH;

    parameter IDLE = 3'b000;
    parameter PD_FIRST = 3'b001;
    parameter PD_MID = 3'b010;
    parameter PD_LAST = 3'b011;
    parameter PD_DROP = 3'b100;
    parameter PD_DROP_LAST = 3'b101;

    reg [PD_WIDTH-1:0] PD;
    reg [2:0] state;

    wire [CELL_NUM_WIDTH-1:0] cell_num = PD[CELL_NUM_WIDTH-1:CELL_NUM_START];
    wire [PKT_LEN_WIDTH-1:0] pkt_len = PD[PKT_LEN_START+PKT_LEN_WIDTH-1:PKT_LEN_START];
    wire [CELL_ADDR_WIDTH-1:0] cell_read_tail = PD[CELL_TAIL_START+CELL_ADDR_WIDTH-1:CELL_TAIL_START];
    wire [CELL_ADDR_WIDTH-1:0] cell_read_head = PD[CELL_HEAD_START+CELL_ADDR_WIDTH-1:CELL_HEAD_START];
    wire [PORT_NUM_WIDTH-1:0] port = PD[PORT_START+PORT_NUM_WIDTH-1:PORT_START];

    reg [CELL_ADDR_WIDTH-1:0] cell_write_tail;
    reg [CELL_ADDR_WIDTH-1:0] cell_write_head;
    reg location;
    reg [CELL_NUM_WIDTH-1:0] cnt;

    assign cell_out = cell_in;

    integer i;
    always @(posedge clk) begin
        if (~rst_n) begin
            state <= #TCQ IDLE;
            PD_rd <= #TCQ 1;
            PD_drop <= #TCQ 0;
            cell_write <= #TCQ 0;
            cell_port <= #TCQ 0;
            cnt <= #TCQ 0;
            cell_read <= #TCQ 1;
            PD_valid_out <= #TCQ 0; 
        end
        else begin
            cell_read <= #TCQ 1;
            PD_valid_out <= #TCQ 0;
            PD_drop <= #TCQ 0;
            case (state)
                IDLE: begin
                    if (PD_valid_in) begin
                        if (free_sram_cells > PD_in[CELL_NUM_START+CELL_NUM_WIDTH-1:CELL_NUM_START]) begin
                            // accept
                            location <= #TCQ 0;
                            state <= #TCQ PD_FIRST;
                            cell_write <= #TCQ 1;
                            cnt <= #TCQ 1;
                            PD <= #TCQ PD_in;
                            cell_port <= #TCQ PD_in[PORT_START+PORT_NUM_WIDTH-1:PORT_START];
                            if (PD_in[CELL_NUM_START+CELL_NUM_WIDTH-1:CELL_NUM_START] == 1) begin
                                PD_rd <= #TCQ 1;
                            end
                            else begin
                                PD_rd <= #TCQ 0;
                            end
                        end
                        else begin
                            // drop
                            state <= #TCQ PD_DROP;
                            cell_write <= #TCQ 0;
                            cnt <= #TCQ 1;
                            if (PD_in[CELL_NUM_START+CELL_NUM_WIDTH-1:CELL_NUM_START] == 1) begin
                                PD_rd <= #TCQ 1;
                            end
                            else begin
                                PD_rd <= #TCQ 0;
                            end
                        end
                    end 
                end
                PD_FIRST: begin
                    cell_write <= #TCQ 1;
                    cell_write_head <= #TCQ cell_write_addr;
                    cell_port <= #TCQ port;
                    if (cell_num == 1) begin
                        cell_write_tail <= #TCQ cell_write_addr;
                        PD_valid_out <= #TCQ 1;
                        PD_out <= #TCQ {location, port, cell_write_addr, cell_write_addr, pkt_len, cell_num};
                        PD_port <= #TCQ port;
                        if (PD_valid_in) begin
                            if (free_sram_cells > PD_in[CELL_NUM_START+CELL_NUM_WIDTH-1:CELL_NUM_START]) begin
                                // accept
                                state <= #TCQ PD_FIRST;
                                cell_write <= #TCQ 1;
                                cnt <= #TCQ 1;
                                PD <= #TCQ PD_in;
                                if (PD_in[CELL_NUM_START+CELL_NUM_WIDTH-1:CELL_NUM_START] == 1) begin
                                    PD_rd <= #TCQ 1;
                                end
                                else begin
                                    PD_rd <= #TCQ 0;
                                end
                            end
                            else begin
                                // drop
                                state <= #TCQ PD_DROP;
                                cell_write <= #TCQ 0;
                                cnt <= #TCQ 1;
                                if (PD_in[CELL_NUM_START+CELL_NUM_WIDTH-1:CELL_NUM_START] == 1) begin
                                    PD_rd <= #TCQ 1;
                                end
                                else begin
                                    PD_rd <= #TCQ 0;
                                end
                            end
                        end
                        else begin
                            state <= #TCQ IDLE;
                            cell_write <= #TCQ 0;
                            cnt <= #TCQ 0;
                        end
                    end
                    else if (cell_num == 2) begin
                        cnt <= #TCQ cnt + 1;
                        PD_rd <= #TCQ 1;
                        state <= #TCQ PD_LAST;
                    end
                    else begin
                        cnt <= #TCQ cnt + 1;
                        state <= #TCQ PD_MID;
                    end
                end
                PD_MID: begin
                    cnt <= #TCQ cnt + 1;
                    if (cnt == cell_num - 1) begin
                        state <= #TCQ PD_LAST;
                        PD_rd <= #TCQ 1;
                    end
                end
                PD_LAST: begin
                    cell_write_tail <= #TCQ cell_write_addr;
                    PD_valid_out <= #TCQ 1;
                    PD_out <= #TCQ {location, port, cell_write_head, cell_write_addr, pkt_len, cell_num};
                    PD_port <= #TCQ port;
                    if (PD_valid_in) begin
                        if (free_sram_cells > PD_in[CELL_NUM_START+CELL_NUM_WIDTH-1:CELL_NUM_START]) begin
                            // accept
                            state <= #TCQ PD_FIRST;
                            cell_write <= #TCQ 1;
                            cnt <= #TCQ 1;
                            PD <= #TCQ PD_in;
                            if (PD_in[CELL_NUM_START+CELL_NUM_WIDTH-1:CELL_NUM_START] == 1) begin
                                PD_rd <= #TCQ 1;
                            end
                            else begin
                                PD_rd <= #TCQ 0;
                            end
                        end
                        else begin
                            // drop
                            state <= #TCQ PD_DROP;
                            cell_write <= #TCQ 0;
                            cnt <= #TCQ 1;
                            if (PD_in[CELL_NUM_START+CELL_NUM_WIDTH-1:CELL_NUM_START] == 1) begin
                                PD_rd <= #TCQ 1;
                            end
                            else begin
                                PD_rd <= #TCQ 0;
                            end
                        end
                    end
                    else begin
                        state <= #TCQ IDLE;
                        cell_write <= #TCQ 0;
                        cnt <= #TCQ 0;
                    end
                end
                PD_DROP: begin
                    if (cell_num == 1) begin
                        PD_drop <= #TCQ 1;
                        if (PD_valid_in) begin
                            if (free_sram_cells > PD_in[CELL_NUM_START+CELL_NUM_WIDTH-1:CELL_NUM_START]) begin
                                // accept
                                state <= #TCQ PD_FIRST;
                                cell_write <= #TCQ 1;
                                cnt <= #TCQ 1;
                                PD <= #TCQ PD_in;
                                if (PD_in[CELL_NUM_START+CELL_NUM_WIDTH-1:CELL_NUM_START] == 1) begin
                                    PD_rd <= #TCQ 1;
                                end
                                else begin
                                    PD_rd <= #TCQ 0;
                                end
                            end
                            else begin
                                // drop
                                state <= #TCQ PD_DROP;
                                cell_write <= #TCQ 0;
                                cnt <= #TCQ 1;
                                if (PD_in[CELL_NUM_START+CELL_NUM_WIDTH-1:CELL_NUM_START] == 1) begin
                                    PD_rd <= #TCQ 1;
                                end
                                else begin
                                    PD_rd <= #TCQ 0;
                                end
                            end
                        end
                        else begin
                            state <= #TCQ IDLE;
                            cell_write <= #TCQ 0;
                            cnt <= #TCQ 0;
                        end
                    end
                    else begin
                        cnt <= #TCQ cnt + 1;
                        if (cnt == cell_num - 1) begin
                            state <= #TCQ PD_DROP_LAST;
                            PD_rd <= #TCQ 1;
                        end
                    end
                end
                PD_DROP_LAST: begin
                    PD_drop <= #TCQ 1;
                    if (PD_valid_in) begin
                        if (free_sram_cells > PD_in[CELL_NUM_START+CELL_NUM_WIDTH-1:CELL_NUM_START]) begin
                            // accept
                            state <= #TCQ PD_FIRST;
                            cell_write <= #TCQ 1;
                            cnt <= #TCQ 1;
                            PD <= #TCQ PD_in;
                            if (PD_in[CELL_NUM_START+CELL_NUM_WIDTH-1:CELL_NUM_START] == 1) begin
                                PD_rd <= #TCQ 1;
                            end
                            else begin
                                PD_rd <= #TCQ 0;
                            end
                        end
                        else begin
                            // drop
                            state <= #TCQ PD_DROP;
                            cell_write <= #TCQ 0;
                            cnt <= #TCQ 1;
                            if (PD_in[CELL_NUM_START+CELL_NUM_WIDTH-1:CELL_NUM_START] == 1) begin
                                PD_rd <= #TCQ 1;
                            end
                            else begin
                                PD_rd <= #TCQ 0;
                            end
                        end
                    end
                    else begin
                        state <= #TCQ IDLE;
                        cell_write <= #TCQ 0;
                        cnt <= #TCQ 0;
                    end
                end
            endcase
        end
    end
endmodule
