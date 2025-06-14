`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 05/26/2025 01:07:30 PM
// Design Name: 
// Module Name: read_first_sch_tb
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


module read_first_sch_tb(

    );
    localparam DATA_WIDTH = 28;

    wire [DATA_WIDTH-1:0] rreq;
    reg rreq_valid;
    wire rreq_rdy;
    reg [22:0] raddr;
    reg rtype = 0;
    reg rlen;

    wire [DATA_WIDTH-1:0] wreq;
    reg wreq_valid;
    wire wreq_rdy;
    reg [22:0] waddr;
    reg wtype = 1;
    reg wlen;

    wire [DATA_WIDTH-1:0] req;
    wire req_valid;
    reg req_rdy;

    sch_read_first #(
        .DATA_WIDTH(DATA_WIDTH)
    ) sch_uut (
        .rqueue_data(rreq),
        .r_valid(rreq_valid),
        .r_rd_en(rreq_rdy),
        .wqueue_data(wreq),
        .w_valid(wreq_valid),
        .w_rd_en(wreq_rdy),
        .data_out(req),
        .valid_out(req_valid),
        .rdy_out(req_rdy)
    );

    assign rreq = {raddr, rtype, rlen};
    assign wreq = {waddr, wtype, wlen};

    initial begin
        #10;
        waddr = 23'h10;
        wlen = 4;
        req_rdy = 1;
        wreq_valid = 1;
        rreq_valid = 0;
        #10;
        waddr = waddr + 8;
        req_rdy = 0;
        #20;
        rreq_valid = 1;
        raddr = 23'h20;
        rlen = 4;
        #10;
        req_rdy = 1;
        #10;
        rreq_valid = 0;
        raddr = 23'hx;
        rlen = 4'hx; 
        req_rdy = 0;
        #30;
        req_rdy = 1;
        #10;
        wreq_valid = 0;
        waddr = 23'hx;
        wlen = 4'hx;
    end

endmodule
