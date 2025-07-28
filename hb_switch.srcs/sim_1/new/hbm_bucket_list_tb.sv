`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07/27/2025 08:21:08 PM
// Design Name: 
// Module Name: hbm_bucket_list_tb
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


module hbm_bucket_list_tb(

    );

    parameter HBM_BUCKET_ADDR_WIDTH = 20;
    
    reg clk;
    reg rst_n;

    reg alloc_en;
    reg free_en;
    wire [HBM_BUCKET_ADDR_WIDTH-1:0] next_hbm_bucket_addr;
    reg [HBM_BUCKET_ADDR_WIDTH-1:0] return_hbm_bucket_addr;

    hbm_bucket_list #(
        .HBM_BUCKET_ADDR_WIDTH(HBM_BUCKET_ADDR_WIDTH)
    ) pd_id_list_i (
        .clk(clk),
        .rst_n(rst_n),
        .alloc_en(alloc_en),
        .free_en(free_en),
        .next_hbm_bucket_addr(next_hbm_bucket_addr),
        .return_hbm_bucket_addr(return_hbm_bucket_addr)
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

        #20
        alloc_en = 0;
        free_en = 1;
        return_hbm_bucket_addr = 1;

        #10
        return_hbm_bucket_addr = 0;
        alloc_en = 1;

        #10
        free_en = 0;
        
        #30
        alloc_en = 0;

    end

endmodule
