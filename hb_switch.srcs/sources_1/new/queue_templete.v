`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 02/27/2025 08:16:29 PM
// Design Name: 
// Module Name: queue_templete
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

`timescale 1ps/1ps
module queue_templete #(
    parameter WIDTH = 64,
    parameter DEPTH = 4,
    parameter TCQ = 100
    )(
        input                           clk,
        input                           rst_n,
        input                           rd_en,
        input                           wr_en,
        input       [WIDTH-1:0]         din,
        output      [WIDTH-1:0]         dout,
        output  reg                     empty,
        output  reg                     full,
        output  reg [$clog2(DEPTH):0]   cnt
        // debug output
        // output debug_write,
        // output debug_read,
        // output [$clog2(DEPTH)-1:0] debug_rd_ptr,
        // output [$clog2(DEPTH)-1:0] debug_wr_ptr
//        output [$clog2(DEPTH):0] debug_cnt_nxt
);
    localparam DEPTH_LOG = $clog2(DEPTH);

    // state register
    reg [DEPTH_LOG-1:0] rd_ptr = 0;
    reg [DEPTH_LOG-1:0] wr_ptr = 0;
    
    (* ram_style = "distributed" *) reg [WIDTH-1:0] data [DEPTH-1:0];

    assign write = ~full && wr_en;
    assign read = ~empty && rd_en;
    reg [DEPTH_LOG:0] cnt_nxt;

//    assign debug_write = write;
//    assign debug_read = read;
//    assign debug_rd_ptr = rd_ptr;
//    assign debug_wr_ptr = wr_ptr;
//    assign debug_cnt_nxt = cnt_nxt;

    // next state logic
    always @(*) begin
        casez ({write, read})
            2'b00: cnt_nxt = cnt;
            2'b01: cnt_nxt = cnt - 1'b1;
            2'b10: cnt_nxt = cnt + 1'b1;
            2'b11: cnt_nxt = cnt;
            default: cnt_nxt = cnt;
        endcase
    end

    assign dout = data[rd_ptr[DEPTH_LOG-1:0]]; // output the first word immediately

    always @(posedge clk) begin
        if (rst_n == 1'b0) begin
            cnt <= #TCQ 1'b0;
            rd_ptr <= #TCQ 1'b0;
            wr_ptr <= #TCQ 1'b0;
            full <= #TCQ 1'b0;
            empty <= #TCQ 1'b1; 
        end
        else begin
            if (write) begin
                wr_ptr <= #TCQ wr_ptr + 1'b1;
                data[wr_ptr] <= din;
            end
            if (read) begin
                rd_ptr <= #TCQ rd_ptr + 1'b1;
            end
            
            // output logic
            cnt <= #TCQ cnt_nxt;
            full <= #TCQ (cnt_nxt == DEPTH);
            empty <= #TCQ (cnt_nxt == 0); 
        end
    end

endmodule
