`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 06/12/2025 02:29:22 PM
// Design Name: 
// Module Name: bram_test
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


module bram_test(

    );

    parameter DATA_WIDTH = 4;
    parameter ADDR_WIDTH = 4;

    reg clk;
    wire [DATA_WIDTH-1:0] r_data;
    reg [DATA_WIDTH-1:0] w_data;
    reg rd_en;
    reg wr_en;
    reg [ADDR_WIDTH-1:0] r_addr;
    reg [ADDR_WIDTH-1:0] w_addr;
    
    bram_test_t bram_test(
        // read port A
        .clka(clk),
        .addra(r_addr),
        .douta(r_data),
        .ena(rd_en),
        .wea(0),
        // write port B
        .clkb(clk),
        .addrb(w_addr),
        .dinb(w_data),
        .enb(wr_en),
        .web(wr_en)
    );

    always begin
        clk = 1'b1;
        #5;
        clk = 1'b0;
        #5;
    end

    initial begin
        rd_en = 0;
        wr_en = 0;
        
        // #11;
        // rd_en = 1;
        // wr_en = 1;
        // w_data = 4'h1;
        // w_addr = 0;
        // r_addr = r_data;
        // #10;
        // w_data = 4'h2;
        // w_addr = w_addr + 1;
        // r_addr = r_data;
        // #10;
        // w_data = 4'h3;
        // w_addr = w_addr + 1;
        // r_addr = r_data;
        // #10;
        // w_data = 4'h4;
        // w_addr = w_addr + 1;
        // r_addr = r_data;
        // #10;
        // w_data = 4'h5;
        // w_addr = w_addr + 1;
        // r_addr = r_data;
        // #10;
        // w_data = 4'h6;
        // w_addr = w_addr + 1;
        // r_addr = r_data;
        // #10;
        // w_data = 4'h7;
        // w_addr = w_addr + 1;
        // r_addr = r_data;
        // #10;
        // w_data = 4'h8;
        // w_addr = w_addr + 1;
        // r_addr = r_data;
        // #10;
        // w_data = 4'h9;
        // w_addr = w_addr + 1;
        // r_addr = r_data;
        // #10;
        // w_data = 4'ha;
        // w_addr = w_addr + 1;
        // r_addr = r_data;
        // #10;
        // w_data = 4'hb;
        // w_addr = w_addr + 1;
        // r_addr = r_data;
        // #10;
        // w_data = 4'hc;
        // w_addr = w_addr + 1;
        // r_addr = r_data;
        // #10;
        // w_data = 4'hd;
        // w_addr = w_addr + 1;
        // r_addr = r_data;
        // #10;
        // w_data = 4'he;
        // w_addr = w_addr + 1;
        // r_addr = r_data;
        // #10;
        // w_data = 4'hf;
        // w_addr = w_addr + 1;
        // r_addr = r_data;
        // #10;
        // w_data = 4'hf;
        // w_addr = w_addr + 1;
        // r_addr = r_data;

        // #10;
        // rd_en = 0;
        // wr_en = 0;

        #11;
        rd_en = 1;
        r_addr = 0;
        #10;
        rd_en = 1;
        r_addr = r_data;
        #10;
        rd_en = 1;
        r_addr = r_data;
        #10;
        rd_en = 1;
        r_addr = r_data;
        #10;
        rd_en = 0;
        r_addr = r_data;
        #10;
        rd_en = 1;
        r_addr = r_data;
        #10;
        rd_en = 1;
        r_addr = r_data;
        #10;
        rd_en = 1;
        r_addr = r_data;
        #10;
        rd_en = 1;
        r_addr = r_data;
        #10;
        rd_en = 1;
        r_addr = r_data;
        #10;
        rd_en = 1;
        r_addr = r_data;

    end

endmodule
