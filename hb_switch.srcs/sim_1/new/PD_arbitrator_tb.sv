`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07/16/2025 07:06:45 PM
// Design Name: 
// Module Name: PD_arbitrator_tb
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


module PD_arbitrator_tb (

    );

    parameter PD_WIDTH = 128;
    parameter PORT_NUM = 4;

    reg [PD_WIDTH-1:0] PD_in [0:PORT_NUM-1];
    reg [PORT_NUM-1:0] PD_valid_in;
    wire PD_rd_in [0:PORT_NUM-1];

    wire [PD_WIDTH-1:0] PD_out;
    wire PD_valid_out;
    reg PD_rd_out;

    reg [PORT_NUM-1:0] PD_prefetch_queue_state;

    pd_arbitrator #(
        .PD_WIDTH(PD_WIDTH),
        .PORT_NUM(PORT_NUM)
    ) pd_arbitrator_i (
        .PD_in(PD_in),
        .PD_valid_in(PD_valid_in),
        .PD_rd_in(PD_rd_in),
        .PD_out(PD_out),
        .PD_valid_out(PD_valid_out),
        .PD_rd_out(PD_rd_out),
        .PD_prefetch_queue_state(PD_prefetch_queue_state)
    );

    initial begin
        PD_valid_in = 0;
        PD_rd_out = 1;
        PD_prefetch_queue_state = ~0;

        #10
        PD_valid_in = 4'b0001;
        PD_in[0] = 1;

        #10
        PD_valid_in = 4'b0000;
        PD_rd_out = 0;

        #30
        PD_valid_in = 4'b0100;
        PD_rd_out = 1;
        PD_in[2] = 2;

        #10
        PD_valid_in = 4'b0000;
        PD_rd_out = 0;

        #20
        PD_prefetch_queue_state = 4'b1101;

        #10
        PD_valid_in = 4'b0010;
        PD_in[1] = 5;
        PD_rd_out = 1;

        #20
        PD_valid_in = 4'b0110;
        PD_in[2] = 10;

        #10
        PD_valid_in = 4'b0010;
        PD_rd_out = 0;

        #10
        PD_prefetch_queue_state = ~0;

        #20
        PD_rd_out = 1;

        #10
        PD_rd_out = 0;
        PD_valid_in = 0;

    end

endmodule
