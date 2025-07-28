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
    parameter PD_ID_WIDTH = 20,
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
    input [PD_ID_WIDTH-1:0] return_pd_id
    );

    reg [PD_ID_WIDTH-1:0] pd_id_tail;

    always @(posedge clk) begin
        if (~rst_n) begin
            pd_id_tail <= #TCQ ~0;
        end
        else begin
            if (free_en) begin
                pd_id_tail <= #TCQ return_pd_id;
            end
        end
    end

    pd_id_mem pd_id_mem_i(
        // port a
        .clka(clk),
        // .rsta(~rst_n),
        .addra(next_pd_id),
        .douta(next_pd_id),
        .ena(alloc_en),
        // port b
        .clkb(clk),
        // .rstb(~rst_n),
        .addrb(pd_id_tail),
        .dinb(return_pd_id),
        .enb(free_en),
        .web(free_en)
    );
endmodule
