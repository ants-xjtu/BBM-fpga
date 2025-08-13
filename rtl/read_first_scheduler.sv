`timescale 1ns / 1ps

module read_first_scheduler #(
    parameter CELL_WBUFFER_ADDR_WIDTH = 6,
    parameter CELL_HBM_ADDR_WIDTH = 23,
    parameter PD_ID_WIDTH = 20,
    parameter CELL_PREFETCH_ADDR_WIDTH = 8,
    parameter CELL_ID_WIDTH = 64,
    parameter TCQ = 1,
    localparam READ_META_WIDTH = CELL_PREFETCH_ADDR_WIDTH + CELL_ID_WIDTH,
    localparam READ_REQ_WIDTH = READ_META_WIDTH + CELL_HBM_ADDR_WIDTH + CELL_WBUFFER_ADDR_WIDTH + PD_ID_WIDTH,
    localparam WRITE_REQ_WIDTH = CELL_HBM_ADDR_WIDTH + CELL_WBUFFER_ADDR_WIDTH + PD_ID_WIDTH,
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
    output reg [CELL_HBM_ADDR_WIDTH-1:0] hbm_addr,
    output [READ_META_WIDTH-1:0] read_meta_out,
    output reg req_valid,
    output req_type,
    output wbuffer_read,
    input req_out_rd,
    input wbuffer_read_rd,
    input read_meta_wbuffer_rd,
    input read_meta_dram_rd,
    // map
    input wbuffer_valid_map [0:WBUFFER_SIZE-1],
    input [PD_ID_WIDTH-1:0] wbuffer_pd_id_map [0:WBUFFER_SIZE-1]
    );

    localparam IDLE = 2'b00;
    localparam READ = 2'b01;
    localparam WRITE = 2'b10;

    localparam WRITE_REQ_PD_ID_START = 0;
    localparam WRITE_REQ_WBUFFER_ADDR_START = WRITE_REQ_PD_ID_START + PD_ID_WIDTH;
    localparam WRITE_REQ_HBM_ADDR_START = WRITE_REQ_WBUFFER_ADDR_START + CELL_WBUFFER_ADDR_WIDTH;

    localparam READ_REQ_PD_ID_START = 0;
    localparam READ_REQ_WBUFFER_ADDR_START = READ_REQ_PD_ID_START + PD_ID_WIDTH;
    localparam READ_REQ_HBM_ADDR_START = READ_REQ_WBUFFER_ADDR_START + CELL_WBUFFER_ADDR_WIDTH;
    localparam READ_REQ_META_START = READ_REQ_HBM_ADDR_START + CELL_HBM_ADDR_WIDTH;

    reg [WRITE_REQ_WIDTH-1:0] wreq;
    reg wreq_valid;
    reg [READ_REQ_WIDTH-1:0] rreq;
    reg rreq_valid;

    reg [1:0] state;
    reg [1:0] cnt;

    wire [CELL_WBUFFER_ADDR_WIDTH-1:0] rreq_wbuffer_addr;
    wire [CELL_WBUFFER_ADDR_WIDTH-1:0] wreq_wbuffer_addr;
    
    wire [PD_ID_WIDTH-1:0] rreq_pd_id;
    wire [PD_ID_WIDTH-1:0] wreq_pd_id;

    wire [CELL_HBM_ADDR_WIDTH-1:0] rreq_hbm_addr;
    wire [CELL_HBM_ADDR_WIDTH-1:0] wreq_hbm_addr;

    // read meta
    wire [READ_META_WIDTH-1:0] rreq_meta;

    assign wreq_pd_id = wreq[WRITE_REQ_PD_ID_START+PD_ID_WIDTH-1:WRITE_REQ_PD_ID_START];
    assign wreq_wbuffer_addr = wreq[WRITE_REQ_WBUFFER_ADDR_START+CELL_WBUFFER_ADDR_WIDTH-1:WRITE_REQ_WBUFFER_ADDR_START];
    assign wreq_hbm_addr = wreq[WRITE_REQ_HBM_ADDR_START+CELL_HBM_ADDR_WIDTH-1:WRITE_REQ_HBM_ADDR_START];

    assign rreq_pd_id = rreq[READ_REQ_PD_ID_START+PD_ID_WIDTH-1:READ_REQ_PD_ID_START];
    assign rreq_wbuffer_addr = rreq[READ_REQ_WBUFFER_ADDR_START+CELL_WBUFFER_ADDR_WIDTH-1:READ_REQ_WBUFFER_ADDR_START];
    assign rreq_hbm_addr = rreq[READ_REQ_HBM_ADDR_START+CELL_HBM_ADDR_WIDTH-1:READ_REQ_HBM_ADDR_START];
    assign read_meta_out = rreq[READ_REQ_META_START+READ_META_WIDTH-1:READ_REQ_META_START];

    always @(*) begin
        if (state == READ) begin
            wbuffer_addr = rreq_wbuffer_addr;
            hbm_addr = rreq_hbm_addr;
        end
        else if (state == WRITE) begin
            wbuffer_addr = wreq_wbuffer_addr;
            hbm_addr = wreq_hbm_addr;
        end
        else begin
            wbuffer_addr = 0;
            hbm_addr = 0;
        end
    end

    assign read_wbuffer_hit
        = wbuffer_valid_map[rreq_wbuffer_addr] && (wbuffer_pd_id_map[rreq_wbuffer_addr] == rreq_pd_id);
    assign write_invalid 
        = (~wbuffer_valid_map[wreq_wbuffer_addr]) || (wbuffer_pd_id_map[wreq_wbuffer_addr] != wreq_pd_id);

    assign req_type = (state == WRITE);
    assign wbuffer_read = (state == READ) ? (read_req_rd && read_wbuffer_hit) : ((state == WRITE) ? ~write_invalid && write_req_rd : 0);

    always @(*) begin
        if (state == IDLE) begin
            req_valid = 0;
        end
        else if (state == READ) begin
            req_valid = 1;
        end
        else begin
            req_valid = ~write_invalid;
        end
    end

    always @(*) begin
        if (~rreq_valid) begin
            read_req_rd = 1;
        end
        else begin
            if (state == READ) begin
                if (read_wbuffer_hit) begin
                    read_req_rd = req_out_rd && wbuffer_read_rd;
                end
                else begin
                    read_req_rd = req_out_rd;
                end
            end
            else begin
                read_req_rd = 0;
            end
        end

        if (~wreq_valid) begin
            write_req_rd = 1;
        end
        else begin
            if (write_invalid) begin
                write_req_rd = 1;
            end
            else if (state == WRITE) begin
                write_req_rd = req_out_rd && wbuffer_read_rd;
            end
            else begin
                write_req_rd = 0;
            end
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            rreq_valid <= #TCQ 0;
            wreq_valid <= #TCQ 0;
        end
        else begin
            if (read_req_rd) begin
                if (read_req_valid) begin
                    rreq_valid <= #TCQ 1;
                    rreq <= #TCQ read_req_in;
                end
                else begin
                    rreq_valid <= #TCQ 0;
                end
            end
            if (write_req_rd) begin
                if (write_req_valid) begin
                    wreq_valid <= #TCQ 1;
                    wreq <= #TCQ write_req_in;
                end
                else begin
                    wreq_valid <= #TCQ 0;
                end
            end
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            state <= #TCQ IDLE;
            cnt <= #TCQ 0;
        end
        else begin
            case (state)
                IDLE: begin
                    if (req_out_rd) begin
                        if (read_req_valid) begin
                            state <= #TCQ READ;
                            cnt <= #TCQ cnt + 1;
                        end
                        else if (write_req_valid) begin
                            state <= #TCQ WRITE;
                            cnt <= #TCQ cnt + 1;
                        end
                    end
                end
                READ: begin
                    if (read_req_rd) begin
                        if (read_req_valid) begin
                            state <= #TCQ READ;
                            cnt <= #TCQ cnt + 1;
                        end
                        else if ((cnt == 0) && (write_req_valid || wreq_valid)) begin
                            state <= #TCQ WRITE;
                            cnt <= #TCQ 0;
                        end
                        else begin
                            state <= #TCQ IDLE;
                            cnt <= #TCQ 0;
                        end
                    end
                end
                WRITE: begin
                    if (write_req_rd) begin
                        if ((cnt == 0) && (read_req_valid || rreq_valid)) begin
                            state <= #TCQ READ;
                            cnt <= #TCQ 0;
                        end
                        else if (write_req_valid) begin
                            state <= #TCQ WRITE;
                            cnt <= #TCQ cnt + 1;
                        end
                        else begin
                            state <= #TCQ IDLE;
                            cnt <= #TCQ 0;
                        end
                    end
                end
            endcase
        end
    end

endmodule
