`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07/15/2025 10:34:01 PM
// Design Name: 
// Module Name: fwft_fifo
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


module fwft_fifo #(
    parameter DATA_WIDTH = 8,
    parameter DEPTH = 8,
    localparam ADDR_WIDTH = $clog2(DEPTH),
    parameter TCQ = 1
)(
    // clock and reset
    input clk,
    input rst_n,
    // read ports
    input rd_en,
    output [DATA_WIDTH-1:0] dout,
    output reg empty,
    // write ports
    input wr_en,
    input [DATA_WIDTH-1:0] din,
    output reg full,
    // cnt
    output reg [ADDR_WIDTH:0] cnt,
    output [ADDR_WIDTH-1:0] head,
    output [ADDR_WIDTH-1:0] tail
    );

    reg [ADDR_WIDTH:0] cnt_nxt;
    reg [ADDR_WIDTH-1:0] rd_ptr;
    reg [ADDR_WIDTH-1:0] wr_ptr;
    // reg [DATA_WIDTH-1:0] first_data;
    // wire [DATA_WIDTH-1:0] read_data;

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

    pd_mem_t pd_mem_i (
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
