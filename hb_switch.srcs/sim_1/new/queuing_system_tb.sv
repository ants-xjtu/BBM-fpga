`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07/27/2025 09:53:27 PM
// Design Name: 
// Module Name: queuing_system_tb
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


module queuing_system_tb(

    );

    parameter PD_WIDTH = 128;
    parameter GLOBAL_PD_ADDR_WIDTH = 10;
    parameter PORT_NUM = 4;
    parameter PORT_NUM_WIDTH = 4;

    reg clk;
    reg rst_n;

    reg [PD_WIDTH-1:0] pd_in;
    reg pd_valid_in;
    reg [PORT_NUM_WIDTH-1:0] pd_port;
    wire pd_global_queue_full [0:PORT_NUM-1];

    wire [PD_WIDTH-1:0] pd_out;
    wire pd_valid_out;
    reg pd_rd_out;
    reg pd_prefetch_queue_full [0:PORT_NUM-1];

    queuing_system #(
        .PD_WIDTH(PD_WIDTH),
        .GLOBAL_PD_ADDR_WIDTH(GLOBAL_PD_ADDR_WIDTH),
        .PORT_NUM(PORT_NUM),
        .PORT_NUM_WIDTH(PORT_NUM_WIDTH)
    ) queuing_system_i (
        .clk(clk),
        .rst_n(rst_n),
        .pd_in(pd_in),
        .pd_valid_in(pd_valid_in),
        .pd_port(pd_port),
        .pd_global_queue_full(pd_global_queue_full),
        .pd_out(pd_out),
        .pd_valid_out(pd_valid_out),
        .pd_rd_out(pd_rd_out),
        .pd_prefetch_queue_full(pd_prefetch_queue_full)
    );

    always begin
        clk = 1;
        #5;
        clk = 0;
        #5; 
    end

    integer i;
    initial begin
        rst_n = 0;
        pd_valid_in = 0;
        pd_rd_out = 1;
        pd_in = 0;
        pd_port = 0;
        for (i = 0; i < PORT_NUM; i++) begin
            pd_prefetch_queue_full[i] = 0;
        end
        
        #11
        rst_n = 1;
        pd_valid_in = 1;
        pd_in = 1024;
        pd_port = 0;

        #10
        pd_valid_in = 0;

        #10
        pd_rd_out = 0;

        #30
        pd_rd_out = 1;

        #30
        pd_valid_in = 1;
        pd_in += 1024;
        pd_port = 2;
        #10
        pd_valid_in = 0;

        #10
        pd_rd_out = 0;

        #30
        pd_rd_out = 1;

        #30
        pd_valid_in = 1;
        pd_in += 1024;
        pd_port = 0;
        #10
        pd_valid_in = 0;

        #10
        pd_rd_out = 0;

        #20
        pd_valid_in = 1;
        pd_in += 1024;
        pd_port = 1;

        #10
        pd_rd_out = 1;
        pd_valid_in = 0;

        #10
        pd_rd_out = 0;

        #20
        pd_valid_in = 1;
        pd_in += 1024;
        pd_port = 2;

        #10
        pd_rd_out = 1;
        pd_valid_in = 0;

        #10
        pd_rd_out = 0;

        #20
        pd_valid_in = 1;
        pd_in += 1024;
        pd_port = 3;

        #10
        pd_rd_out = 1;
        pd_valid_in = 0;

        #10
        pd_rd_out = 0;

        #20
        pd_valid_in = 1;
        pd_in += 1024;
        pd_port = 1;

        #10
        pd_rd_out = 1;
        pd_valid_in = 0;

        #10
        pd_rd_out = 0;

        #20
        pd_valid_in = 1;
        pd_in += 1024;
        pd_port = 1;

        #10
        pd_rd_out = 1;
        pd_valid_in = 0;

        #10
        pd_rd_out = 0;

        #20
        pd_valid_in = 1;
        pd_in += 1024;
        pd_port = 1;

        #10
        pd_rd_out = 1;
        pd_valid_in = 0;

        #10
        pd_rd_out = 0;
        pd_prefetch_queue_full[1] = 1;

        #20
        pd_valid_in = 1;
        pd_in += 1024;
        pd_port = 1;

        #10
        pd_rd_out = 1;
        pd_valid_in = 0;

        #120
        pd_prefetch_queue_full[1] = 0;

        #10
        pd_rd_out = 0;


    end

endmodule
