`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07/24/2025 10:54:42 PM
// Design Name: 
// Module Name: pd_id_list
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


module pd_id_list #(
    parameter PD_ID_WIDTH = 18,
    parameter TCQ = 1
)(
    // clock and reset
    input clk,
    input rst_n,
    // alloc port
    input alloc_en,
    output [PD_ID_WIDTH-1:0] next_pd_id,
    // free port
    input free_en,
    input [PD_ID_WIDTH-1:0] return_pd_id,
    // debug
    output [PD_ID_WIDTH-1:0] d_pd_id_tail
    );

    localparam BRAM_ADDR_WIDTH = 18;

    reg [BRAM_ADDR_WIDTH-1:0] b_pd_id_tail;
    wire [BRAM_ADDR_WIDTH-1:0] b_next_pd_id;
    wire [BRAM_ADDR_WIDTH-1:0] b_return_pd_id;

    assign next_pd_id = b_next_pd_id;
    assign b_return_pd_id = return_pd_id;

    // debug
    assign d_pd_id_tail = b_pd_id_tail;

    always @(posedge clk) begin
        if (~rst_n) begin
            b_pd_id_tail <= #TCQ {PD_ID_WIDTH{1'b1}};
        end
        else begin
            if (free_en) begin
                b_pd_id_tail <= #TCQ b_return_pd_id;
            end
        end
    end

    pd_id_mem pd_id_mem_i(
        // port a
        .clka(clk),
        .addra(b_next_pd_id),
        .douta(b_next_pd_id),
        .ena(alloc_en),
        .wea(1'b0),
        // port b
        .clkb(clk),
        .addrb(b_pd_id_tail),
        .dinb(b_return_pd_id),
        .enb(free_en),
        .web(free_en)
    );
endmodule
