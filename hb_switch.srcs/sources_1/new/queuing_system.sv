`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07/25/2025 12:04:44 AM
// Design Name: 
// Module Name: queuing_system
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


module queuing_system #(
    parameter PD_WIDTH = 128,
    parameter GLOBAL_PD_ADDR_WIDTH = 10,
    parameter PORT_NUM = 4,
    parameter PORT_NUM_WIDTH = 4,
    parameter TCQ = 1
)(
    // clock and reset
    input clk,
    input rst_n,
    // PD in
    input [PD_WIDTH-1:0] pd_in,
    input pd_valid_in,
    input [PORT_NUM_WIDTH-1:0] pd_port,
    output pd_global_queue_full [0:PORT_NUM-1],
    // PD out
    output [PD_WIDTH-1:0] pd_out,
    output pd_valid_out,
    input pd_rd_out,
    input pd_prefetch_queue_full [0:PORT_NUM-1]
    );

    reg [PD_WIDTH-1:0] pd_in_array [0:PORT_NUM-1];
    reg pd_valid_in_array [0:PORT_NUM-1];
    reg [PD_WIDTH-1:0] pd_out_array [0:PORT_NUM-1];
    reg pd_empty_out_array [0:PORT_NUM-1];
    reg pd_valid_out_array [0:PORT_NUM-1];
    reg pd_rd_array [0:PORT_NUM-1];

    integer j;
    always @(*) begin
        pd_in_array[pd_port] = pd_in;
        pd_valid_in_array[pd_port] = pd_valid_in; 
    end

    always @(*) begin
        for (j = 0; j < PORT_NUM; j++) begin
            pd_valid_out_array[j] = ~pd_empty_out_array[j];
        end
    end

    genvar i;
    generate
        for (i = 0; i < PORT_NUM; i++) begin: pd_global_queue_set
            global_pd_fifo #(
                .PD_WIDTH(PD_WIDTH),
                .PD_NUM_WIDTH(GLOBAL_PD_ADDR_WIDTH)
            ) global_pd_fifo_i (
                .clk(clk),
                .rst_n(rst_n),
                .wr_en(pd_valid_in_array[i]),
                .din(pd_in_array[i]),
                .full(pd_global_queue_full[i]),
                .rd_en(pd_rd_array[i]),
                .dout(pd_out_array[i]),
                .empty(pd_empty_out_array[i])
            );
        end
    endgenerate

    pd_arbitrator #(
        .PD_WIDTH(PD_WIDTH),
        .PORT_NUM(PORT_NUM)
    ) pd_arbitrator_i (
        .pd_in(pd_out_array),
        .pd_valid_in(pd_valid_out_array),
        .pd_rd_in(pd_rd_array),
        .pd_out(pd_out),
        .pd_valid_out(pd_valid_out),
        .pd_rd_out(pd_rd_out),
        .pd_prefetch_queue_full(pd_prefetch_queue_full)
    );

endmodule
