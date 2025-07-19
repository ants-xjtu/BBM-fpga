`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07/19/2025 09:56:42 PM
// Design Name: 
// Module Name: pkt_id_list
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


module pkt_id_list #(
    parameter PD_ID_WIDTH = 20,
    parameter TCQ = 1
)(
    // clock and reset
    input clk,
    input rst_n,
    // alloc port
    input alloc,
    output [PD_ID_WIDTH-1:0] next_pd_id,
    // free port
    input free,
    input [PD_ID_WIDTH-1:0] free_pd_id
    );

    reg [PD_ID_WIDTH-1:0] pd_id_tail;

    always @(posedge clk) begin
        if (~rst_n) begin
            pd_id_tail <= #TCQ ~0;
        end
        else begin
            if (free) begin
                pd_id_tail <= #TCQ free_pd_id;
            end
        end
    end

    pkt_id_mem pkt_id_mem_i(
        // port a
        .clka(clk),
        // .rsta(~rst_n),
        .addra(next_pd_id),
        .douta(next_pd_id),
        .ena(alloc),
        // port b
        .clkb(clk),
        // .rstb(~rst_n),
        .addrb(pd_id_tail),
        .dinb(free_pd_id),
        .enb(free),
        .web(free)
    );

endmodule
