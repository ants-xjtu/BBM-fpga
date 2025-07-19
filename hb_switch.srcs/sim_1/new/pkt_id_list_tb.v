`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07/19/2025 11:37:23 PM
// Design Name: 
// Module Name: pkt_id_list_tb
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


module pkt_id_list_tb(

    );

    parameter PD_ID_WIDTH = 20;
    
    reg clk;
    reg rst_n;
    reg alloc;
    reg free;
    wire [PD_ID_WIDTH-1:0] next_pd_id;
    reg [PD_ID_WIDTH-1:0] free_pd_id;

    pkt_id_list #(
        .PD_ID_WIDTH(PD_ID_WIDTH)
    ) pkt_id_list_i (
        .clk(clk),
        .rst_n(rst_n),
        .alloc(alloc),
        .free(free),
        .next_pd_id(next_pd_id),
        .free_pd_id(free_pd_id)
    );

    always begin
        clk = 1;
        #5;
        clk = 0;
        #5;
    end

    initial begin
        rst_n = 0;
        free = 0;
        alloc = 0;
        
        #1
        rst_n = 1;

        #10
        alloc = 1;

        #20
        alloc = 0;
        free = 1;
        free_pd_id = 1;

        #10
        free_pd_id = 0;
        alloc = 1;

        #10
        free = 0;
        
        #30
        alloc = 0;

    end

endmodule
