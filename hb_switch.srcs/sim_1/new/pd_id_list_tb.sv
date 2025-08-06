`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07/27/2025 07:21:35 PM
// Design Name: 
// Module Name: pd_id_list_tb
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


module pd_id_list_tb(

    );

    parameter PD_ID_WIDTH = 4;
    localparam DEPTH = 1 << PD_ID_WIDTH;

    reg clk;
    reg rst_n;

    reg alloc_en;
    reg free_en;
    wire [PD_ID_WIDTH-1:0] next_pd_id;
    reg [PD_ID_WIDTH-1:0] return_pd_id;
    // debug
    wire [PD_ID_WIDTH-1:0] d_pd_id_tail;

    pd_id_list #(
        .PD_ID_WIDTH(PD_ID_WIDTH)
    ) pd_id_list_i (
        .clk(clk),
        .rst_n(rst_n),
        .alloc_en(alloc_en),
        .free_en(free_en),
        .next_pd_id(next_pd_id),
        .return_pd_id(return_pd_id),
        .d_pd_id_tail(d_pd_id_tail)
    );

    always begin
        clk = 1;
        #5;
        clk = 0;
        #5;
    end

    initial begin
        rst_n = 0;
        free_en = 0;
        alloc_en = 0;
        
        #11
        rst_n = 1;

        #10
        alloc_en = 1;

        #10
        alloc_en = 0;

        #10
        free_en = 1;
        return_pd_id = 0;

        #10
        free_en = 0;
        
        #10;
        repeat (DEPTH) begin
            alloc_en = 1;
            #10;
        end
        alloc_en = 0;

        repeat (DEPTH) begin
            free_en = 1;
            return_pd_id += 1;
            #10;
        end
        free_en = 0;

        #10;
        alloc_en = 1;
        
        #20
        free_en = 1;
        return_pd_id = 1;

        #10
        return_pd_id = 2;

        #10
        alloc_en = 0;
        return_pd_id = 3;

        #10
        return_pd_id = 4;

        #10
        free_en = 0;

        #10
        repeat (DEPTH) begin
            alloc_en = 1;
            #10;
            free_en = 1;
            alloc_en = 0;
            return_pd_id += 1;
            #10;
            free_en = 0; 
        end
    end

endmodule
