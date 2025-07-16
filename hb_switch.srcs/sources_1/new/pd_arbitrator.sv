`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07/16/2025 06:01:17 PM
// Design Name: 
// Module Name: pd_arbitrator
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


module pd_arbitrator#(
    parameter PD_WIDTH = 128,
    parameter PORT_NUM = 4,
    parameter TCQ = 1
)(
    // PD in
    input [PD_WIDTH-1:0] PD_in [0:PORT_NUM-1],
    input [PORT_NUM-1:0] PD_valid_in,
    output reg PD_rd_in [0:PORT_NUM-1],
    // PD out
    output reg [PD_WIDTH-1:0] PD_out,
    output reg PD_valid_out,
    input PD_rd_out,
    // queue state, 0 for full
    input [PORT_NUM-1:0] PD_queue_state
    );

    wire [PORT_NUM-1:0] admin_per_port = PD_valid_in & PD_queue_state;

    interger i;
    always @(*) begin
        PD_valid_out = 0;
        for (i = 0; i < PORT_NUM; i++) begin
            PD_rd_in[i] = 0;
        end
        for (i = 0; i < PORT_NUM; i++) begin
            if (admin_per_port[i]) begin
                PD_valid_out = 1;
                PD_out = PD_in[i];
                PD_rd_in[i] = PD_rd_out;
                break;
            end
        end
    end

endmodule
