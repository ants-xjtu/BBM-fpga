`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07/27/2025 09:11:49 PM
// Design Name: 
// Module Name: pd_arbitrator_tb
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


module pd_arbitrator_tb(

    );

    parameter PD_WIDTH = 128;
    parameter PORT_NUM = 4;

    reg [PD_WIDTH-1:0] pd_in [0:PORT_NUM-1];
    reg pd_valid_in [0:PORT_NUM-1];
    wire pd_rd_in [0:PORT_NUM-1];

    wire [PD_WIDTH-1:0] pd_out;
    wire pd_valid_out;
    reg pd_rd_out;

    reg pd_prefetch_queue_full [0:PORT_NUM-1];

    pd_arbitrator #(
        .PD_WIDTH(PD_WIDTH),
        .PORT_NUM(PORT_NUM)
    ) pd_arbitrator_i (
        .pd_in(pd_in),
        .pd_valid_in(pd_valid_in),
        .pd_rd_in(pd_rd_in),
        .pd_out(pd_out),
        .pd_valid_out(pd_valid_out),
        .pd_rd_out(pd_rd_out),
        .pd_prefetch_queue_full(pd_prefetch_queue_full)
    );

    integer i;
    initial begin
        pd_rd_out = 1;
        for (i = 0; i < PORT_NUM; i++) begin
            pd_valid_in[i] = 0;
            pd_prefetch_queue_full[i] = 0;
        end

        #10
        pd_valid_in[0] = 1;
        pd_in[0] = 1;

        #10
        pd_valid_in[0] = 0;
        pd_rd_out = 0;

        #30
        pd_valid_in[2] = 1;
        pd_rd_out = 1;
        pd_in[2] = 2;

        #10
        pd_valid_in[2] = 0;
        pd_rd_out = 0;

        #20
        pd_prefetch_queue_full[1] = 1;

        #10
        pd_valid_in[1] = 1;
        pd_in[1] = 5;
        pd_rd_out = 1;

        #20
        pd_valid_in[2] = 1;
        pd_in[2] = 10;

        #10
        pd_valid_in[2] = 0;
        pd_rd_out = 0;

        #10
        pd_prefetch_queue_full[1] = 0;

        #20
        pd_rd_out = 1;

        #10
        pd_rd_out = 0;
        pd_valid_in[1] = 0;

    end

endmodule
