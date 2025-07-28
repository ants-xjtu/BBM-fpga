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
    parameter PORT_NUM = 4
)(
    // PD in
    input [PD_WIDTH-1:0] pd_in [0:PORT_NUM-1],
    input pd_valid_in [0:PORT_NUM-1],
    output reg pd_rd_in [0:PORT_NUM-1],
    // PD out
    output reg [PD_WIDTH-1:0] pd_out,
    output reg pd_valid_out,
    input pd_rd_out,
    // queue state, 0 for full
    input pd_prefetch_queue_full [0:PORT_NUM-1]
    );

    reg admin_per_port [0:PORT_NUM-1];

    integer i;
    
    always @(*) begin
        for (i = 0; i < PORT_NUM; i++) begin
            admin_per_port[i] = (~pd_prefetch_queue_full[i]) & pd_valid_in[i]; 
        end
    end
    
    always @(*) begin
        pd_valid_out = 0;
        for (i = 0; i < PORT_NUM; i++) begin
            pd_rd_in[i] = 0;
        end
        for (i = 0; i < PORT_NUM; i++) begin
            if (admin_per_port[i]) begin
                pd_valid_out = 1;
                pd_out = pd_in[i];
                pd_rd_in[i] = pd_rd_out;
                break;
            end
        end
    end

endmodule
