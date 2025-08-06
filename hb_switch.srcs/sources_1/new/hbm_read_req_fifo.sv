`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07/29/2025 11:57:13 AM
// Design Name: 
// Module Name: hbm_read_req_fifo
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


module hbm_read_req_fifo #(
    parameter CELL_ID_WIDTH = 64,
    parameter CELL_PREFETCH_ADDR_WIDTH = 8,
    localparam READ_META_WIDTH = CELL_PREFETCH_ADDR_WIDTH + CELL_ID_WIDTH,
    parameter CELL_HBM_ADDR_WIDTH = 23,
    parameter CELL_WBUFFER_ADDR_WIDTH = 6,
    parameter PD_ID_WIDTH = 18,
    localparam READ_REQ_WIDTH = READ_META_WIDTH + CELL_HBM_ADDR_WIDTH + CELL_WBUFFER_ADDR_WIDTH + PD_ID_WIDTH,
    parameter TCQ = 1
)(
    // clock and reset
    input clk,
    input rst_n,
    // read ports
    input rd_en,
    output [READ_REQ_WIDTH-1:0] dout,
    output reg empty,
    // write ports
    input wr_en,
    input [READ_REQ_WIDTH-1:0] din,
    output reg full
    );

    localparam DEPTH = 1 << CELL_WBUFFER_ADDR_WIDTH;

    reg [CELL_WBUFFER_ADDR_WIDTH:0] cnt_nxt;
    reg [CELL_WBUFFER_ADDR_WIDTH:0] cnt;
    reg [CELL_WBUFFER_ADDR_WIDTH-1:0] rd_ptr;
    reg [CELL_WBUFFER_ADDR_WIDTH-1:0] wr_ptr;

    localparam BRAM_ADDR_WIDTH = 6;
    localparam BRAM_DATA_WIDTH = 119;

    wire [BRAM_DATA_WIDTH-1:0] b_din;
    wire [BRAM_ADDR_WIDTH-1:0] b_wr_ptr;
    wire [BRAM_DATA_WIDTH-1:0] b_dout;
    wire [BRAM_ADDR_WIDTH-1:0] b_rd_ptr;

    assign dout = b_dout;
    assign b_din = din;
    assign b_rd_ptr = rd_ptr;
    assign b_wr_ptr = wr_ptr;

    assign write = ~full & wr_en;
    assign read = ~empty & rd_en;

    assign write_ram = write;
    assign read_ram = (empty) ? write_ram : read;

    assign head = rd_ptr;
    assign tail = wr_ptr;

    always @(*) begin
        casez ({write, read})
            2'b00: cnt_nxt = cnt;
            2'b01: cnt_nxt = cnt - 1;
            2'b10: cnt_nxt = cnt + 1;
            2'b11: cnt_nxt = cnt;
            default: cnt_nxt = cnt;
        endcase
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            cnt <= #TCQ 0;
            rd_ptr <= #TCQ 0;
            wr_ptr <= #TCQ 0;
            empty <= #TCQ 1;
            full <= #TCQ 1;
        end
        else begin
            cnt <= #TCQ cnt_nxt;
            full <= #TCQ (cnt_nxt == DEPTH);
            empty <= #TCQ (cnt_nxt == 0);
            if (write_ram) begin
                wr_ptr <= #TCQ wr_ptr + 1;
            end
            if (read_ram && (cnt_nxt > 0)) begin
                rd_ptr <= #TCQ rd_ptr + 1;
            end
        end
    end

    hbm_read_req_mem hbm_read_req_mem_i (
        // port A
        .clka(clk),
        .ena(write_ram),
        .wea(write_ram),
        .dina(b_din),
        .addra(b_wr_ptr),
        // port B
        .clkb(clk),
        .enb(read_ram),
        .web(1'b0),
        .doutb(b_dout),
        .addrb(b_rd_ptr)
    );
endmodule
