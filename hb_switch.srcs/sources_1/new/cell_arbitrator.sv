`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 08/03/2025 04:58:11 PM
// Design Name: 
// Module Name: cell_arbitrator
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


module cell_arbitrator #(
    parameter DATA_WIDTH = 2048,
    parameter CELL_PREFETCH_ADDR_WIDTH = 8,
    parameter CELL_ID_WIDTH = 64,
    localparam READ_META_WIDTH = CELL_PREFETCH_ADDR_WIDTH + CELL_ID_WIDTH,
    parameter TCQ = 1
)(
    // clock and reset
    input clk,
    input rst_n,
    // port 1
    input [DATA_WIDTH-1:0] rdata_in_0,
    input [READ_META_WIDTH-1:0] read_meta_in_0,
    input rdata_valid_in_0,
    output reg rdata_rd_in_0,
    // port 2
    input [DATA_WIDTH-1:0] rdata_in_1,
    input [READ_META_WIDTH-1:0] read_meta_in_1,
    input rdata_valid_in_1,
    output reg rdata_rd_in_1,
    // output 
    output reg [DATA_WIDTH-1:0] rdata_out,
    output reg [READ_META_WIDTH-1:0] read_meta_out,
    output rdata_valid_out,
    input rdata_rd_out
    );

    reg [DATA_WIDTH-1:0] rdata_0;
    reg [READ_META_WIDTH-1:0] read_meta_0;
    reg rdata_valid_0;

    reg [DATA_WIDTH-1:0] rdata_1;
    reg [READ_META_WIDTH-1:0] read_meta_1;
    reg rdata_valid_1;

    wire [CELL_ID_WIDTH-1:0] rdata_id_0;
    wire [CELL_ID_WIDTH-1:0] rdata_id_1;

    assign rdata_id_0 = read_meta_0[CELL_ID_WIDTH-1:0];
    assign rdata_id_1 = read_meta_1[CELL_ID_WIDTH-1:0];

    always @(posedge clk) begin
        if (~rst_n) begin
            rdata_valid_0 <= #TCQ 0;
            rdata_valid_1 <= #TCQ 0;
        end
        else begin
            if (rdata_rd_in_0) begin
                if (rdata_valid_in_0) begin
                    rdata_valid_0 <= #TCQ 1;
                    rdata_0 <= #TCQ rdata_in_0;
                    read_meta_0 <= #TCQ read_meta_in_0;
                end
                else begin
                    rdata_valid_0 <= #TCQ 0;
                end
            end
            if (rdata_rd_in_1) begin
                if (rdata_valid_in_1) begin
                    rdata_valid_1 <= #TCQ 1;
                    rdata_1 <= #TCQ rdata_in_1;
                    read_meta_1 <= #TCQ read_meta_in_1;
                end
                else begin
                    rdata_valid_1 <= #TCQ 0;
                end
            end
        end
    end

    assign rdata_valid_out = rdata_valid_0 || rdata_valid_1;

    always @(*) begin
        if (rdata_valid_0 && rdata_valid_1) begin
            if (rdata_id_0 < rdata_id_1) begin
                rdata_rd_in_0 = rdata_rd_out;
                rdata_rd_in_1 = 0;
                rdata_out = rdata_0;
                read_meta_out = read_meta_0;
            end
            else begin
                rdata_out = rdata_1;
                read_meta_out = read_meta_1;
                rdata_rd_in_1 = rdata_rd_out;
                rdata_rd_in_0 = 0;
            end
        end
        else if (rdata_valid_0) begin
            rdata_out = rdata_0;
            read_meta_out = read_meta_0;
            rdata_rd_in_0 = rdata_rd_out;
            rdata_rd_in_1 = 1;
        end
        else if (rdata_valid_1) begin
            rdata_out = rdata_1;
            read_meta_out = read_meta_1;
            rdata_rd_in_1 = rdata_rd_out;
            rdata_rd_in_0 = 1;
        end
        else begin
            rdata_rd_in_0 = 1;
            rdata_rd_in_1 = 1;
        end
    end

endmodule
