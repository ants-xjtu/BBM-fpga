`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07/28/2025 12:33:33 PM
// Design Name: 
// Module Name: sram_read_data_fifo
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


module sram_read_data_fifo #(
    parameter SRAM_READ_DATA_WIDTH = 2120,
    parameter SRAM_READ_DATA_ADDR_WIDTH = 6,
    parameter TCQ = 1
)(
    // clock and reset
    input clk,
    input rst_n,
    // read ports
    input rd_en,
    output [SRAM_READ_DATA_WIDTH-1:0] dout,
    output reg empty,
    // write ports
    input wr_en,
    input [SRAM_READ_DATA_WIDTH-1:0] din,
    output reg full,
    // cnt
    output reg [SRAM_READ_DATA_ADDR_WIDTH:0] cnt,
    output [SRAM_READ_DATA_ADDR_WIDTH-1:0] head,
    output [SRAM_READ_DATA_ADDR_WIDTH-1:0] tail
    );

    localparam DEPTH = 1 << SRAM_READ_DATA_ADDR_WIDTH;

    reg [SRAM_READ_DATA_ADDR_WIDTH:0] cnt_nxt;
    reg [SRAM_READ_DATA_ADDR_WIDTH-1:0] rd_ptr;
    reg [SRAM_READ_DATA_ADDR_WIDTH-1:0] wr_ptr;

    assign d_cnt = cnt; 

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
            full <= #TCQ 0;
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

    sram_read_data_mem sram_read_data_mem_i (
        // port A
        .clka(clk),
        .ena(write_ram),
        .wea(write_ram),
        .dina(din),
        .addra(wr_ptr),
        // port B
        .clkb(clk),
        .enb(read_ram),
        .doutb(dout),
        .addrb(rd_ptr)
    );
endmodule
