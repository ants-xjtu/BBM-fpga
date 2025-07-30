`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07/28/2025 06:24:42 PM
// Design Name: 
// Module Name: read_first_scheduler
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


module read_first_scheduler #(
    parameter CELL_WBUFFER_ADDR_WIDTH = 6,
    parameter PD_ID_WIDTH = 20,
    parameter TCQ = 1,
    localparam READ_REQ_WIDTH = CELL_WBUFFER_ADDR_WIDTH + PD_ID_WIDTH,
    localparam WRITE_REQ_WIDTH = CELL_WBUFFER_ADDR_WIDTH + PD_ID_WIDTH,
    localparam WBUFFER_SIZE = 1 << CELL_WBUFFER_ADDR_WIDTH
)(
    // clock and reset
    input clk,
    input rst_n,
    // read req
    input [READ_REQ_WIDTH-1:0] read_req_in,
    input read_req_valid,
    output reg read_req_rd,
    // write req
    input [WRITE_REQ_WIDTH-1:0] write_req_in,
    input write_req_valid,
    output reg write_req_rd,
    // req out
    output reg [CELL_WBUFFER_ADDR_WIDTH-1:0] wbuffer_addr,
    output wbuffer_addr_valid,
    output is_read_req,
    input req_out_rd,
    // map
    input wbuffer_valid_map [0:WBUFFER_SIZE-1],
    input [PD_ID_WIDTH-1:0] wbuffer_pd_id_map [0:WBUFFER_SIZE-1]
    );

    localparam IDLE = 2'b00;
    localparam READ = 2'b01;
    localparam WRITE = 2'b10;

    reg [WRITE_REQ_WIDTH-1:0] wreq;
    reg wreq_valid;
    reg [READ_REQ_WIDTH-1:0] rreq;
    reg rreq_valid;

    reg [1:0] state;

    wire [CELL_WBUFFER_ADDR_WIDTH-1:0] rreq_wbuffer_addr;
    wire [CELL_WBUFFER_ADDR_WIDTH-1:0] wreq_wbuffer_addr;
    wire [PD_ID_WIDTH-1:0] rreq_pd_id;

    assign wreq_pd_id = wreq[PD_ID_WIDTH-1:0];
    assign wreq_wbuffer_addr = wreq[PD_ID_WIDTH+CELL_WBUFFER_ADDR_WIDTH-1:PD_ID_WIDTH];

    assign rreq_pd_id = rreq[PD_ID_WIDTH-1:0];
    assign rreq_wbuffer_addr = rreq[PD_ID_WIDTH+CELL_WBUFFER_ADDR_WIDTH-1:PD_ID_WIDTH];

    always @(*) begin
        if (state == READ) begin
            wbuffer_addr = rreq_wbuffer_addr;
        end
        else if (state == WRITE) begin
            wbuffer_addr = wreq_wbuffer_addr;
        end
        else begin
            wbuffer_addr = 0;
        end
    end

    always @(*) begin
        if (req_out_rd) begin
            case (state)
                IDLE: begin
                    read_req_rd = (rreq_valid) ? 0 : 1;
                    write_req_rd = (wreq_valid) ? 0 : 1;
                end
                READ: begin
                    read_req_rd = 1;
                    write_req_rd = (wreq_valid) ? 0 : 1;
                end
                WRITE: begin
                    read_req_rd = (rreq_valid) ? 0 : 1;
                    write_req_rd = 1;
                end
            endcase
        end
        else begin
           read_req_rd = 0;
           write_req_rd = 0; 
        end
    end

    assign is_read_req = (state == READ) ? req_out_rd : 0;
    assign wbuffer_addr_valid = (state == WRITE) ? 
        (req_out_rd && wbuffer_valid_map[wreq_wbuffer_addr] && wbuffer_pd_id_map[wreq_wbuffer_addr] == wreq_pd_id) 
        : ( (state == READ) ? (req_out_rd && wbuffer_valid_map[rreq_wbuffer_addr] 
            && wbuffer_pd_id_map[rreq_wbuffer_addr] == rreq_pd_id) : 0);

    integer i;
    always @(posedge clk) begin
        if (~rst_n) begin
            rreq_valid <= #TCQ 0;
            wreq_valid <= #TCQ 0;
            state <= #TCQ IDLE;
        end
        else begin
            if (req_out_rd && ~read_req_valid && ~write_req_valid) begin
                state <= #TCQ IDLE;
            end

            if (read_req_valid && read_req_rd) begin
                rreq_valid <= #TCQ 1;
                rreq <= #TCQ read_req_in;
                state <= #TCQ READ;
            end
            else if (read_req_rd && ~read_req_valid) begin
                rreq_valid <= #TCQ 0;
            end

            if (write_req_valid && write_req_rd) begin
                wreq_valid <= #TCQ 1;
                wreq <= #TCQ write_req_in;
                if (~read_req_valid) begin
                    state <= #TCQ WRITE;
                end
            end
            else if (write_req_rd && ~write_req_valid) begin
                wreq_valid <= #TCQ 0;
            end
        end
    end

endmodule
