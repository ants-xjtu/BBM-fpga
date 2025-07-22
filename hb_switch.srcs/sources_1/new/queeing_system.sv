`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07/22/2025 03:24:55 PM
// Design Name: 
// Module Name: queeing_system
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


module queeing_system #(
    parameter PD_WIDTH = 128,
    parameter PORT_NUM = 4,
    parameter TCQ = 1
)(
    // clock and reset
    input clk,
    input rst_n,
    // PD in
    input [PD_WIDTH-1:0] PD_in,
    input PD_valid_in,
    input PD_port,
    // PD out
    output [PD_WIDTH-1:0] PD_out,
    output PD_valid_out,
    input PD_rd_out
    );

    reg [PD_WIDTH-1:0] PD_in_array [0:PORT_NUM-1];
    reg PD_valid_in_array [0:PORT_NUM-1];
    reg [PD_WIDTH-1:0] PD_out_array [0:PORT_NUM-1];
    reg PD_valid_out_array [0:PORT_NUM-1];
    reg PD_rd_array [0:PORT_NUM-1];

    always @(*) begin
        PD_in_array[PD_port] = PD_in;
        PD_valid_in_array[PD_port] = PD_valid_in; 
    end

    genvar i;
    generate
        for (i = 0; i < PORT_NUM; i++) begin: PD_queue_global
            fwft_fifo #(
                .DATA_WIDTH(PD_WIDTH)
            )(
                .clk(clk),
                .rst_n(rst_n),
                .wr_en(PD_valid_in_array[i]),
                .din(PD_in_array[i]),
                .rd_en(PD_rd_array[i]),
                .dout(PD_out_array[i]),
                .empty(PD_valid_out_array[i])
            );
        end
    endgenerate

    pd_arbitrator #(
        .PD_WIDTH(PD_WIDTH),
        .PORT_NUM(PORT_NUM)
    ) pd_arbitrator_i (
        .PD_in(PD_out_array[i]),
        .PD_valid_in(PD_valid_out_array[i]),
        .PD_rd_in(PD_rd_array[i]),
        .PD_out(PD_out),
        .PD_valid_out(PD_valid_out),
        .PD_rd_out(PD_rd_out)
    );

endmodule
