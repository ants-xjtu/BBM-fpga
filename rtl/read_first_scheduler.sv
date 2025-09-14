`timescale 1ns / 1ps

module read_first_scheduler #(
    parameter WBUFFER_ADDR_WIDTH = 8,
    parameter HBM_ADDR_WIDTH_PER_AXI_PORT = 23,
    parameter DRAM_BUCKET_ADDR_WIDTH = 16,
    parameter PREFETCH_ADDR_WIDTH = 8,
    parameter CELL_ID_WIDTH = 64,
    parameter BATCH_SIZE = 1,
    parameter TCQ = 1,
    localparam SRAM_READ_META_WIDTH = PREFETCH_ADDR_WIDTH + CELL_ID_WIDTH,
    localparam DRAM_READ_META_WIDTH = SRAM_READ_META_WIDTH + DRAM_BUCKET_ADDR_WIDTH,
    localparam READ_REQ_WIDTH = SRAM_READ_META_WIDTH + HBM_ADDR_WIDTH_PER_AXI_PORT + WBUFFER_ADDR_WIDTH,
    localparam WRITE_REQ_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + WBUFFER_ADDR_WIDTH,
    localparam WBUFFER_SIZE = 1 << WBUFFER_ADDR_WIDTH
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
    output reg [WBUFFER_ADDR_WIDTH-1:0] wbuffer_addr,
    output reg [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] dram_addr,
    output [DRAM_READ_META_WIDTH-1:0] read_meta_out,
    output reg req_valid,
    output req_type,
    output wbuffer_read,
    input req_out_rd,
    input wbuffer_read_rd,
    input read_meta_wbuffer_rd,
    input read_meta_dram_rd,
    // map
    input [WBUFFER_SIZE-1:0] wbuffer_valid_map,
    input [DRAM_BUCKET_ADDR_WIDTH-1:0] wbuffer_id_map [0:WBUFFER_SIZE-1],
    // start signal
    output reg running // need reset
    );

    localparam IDLE = 2'b00;
    localparam READ = 2'b01;
    localparam WRITE = 2'b10;

    // internal reg
    // need reset
    reg wreq_reg_valid;
    reg rreq_reg_valid;
    reg [1:0] state;
    reg [4:0] cnt;
    // do not need reset
    reg [WRITE_REQ_WIDTH-1:0] wreq_reg = 0;
    reg [READ_REQ_WIDTH-1:0] rreq_reg = 0;

    wire [WBUFFER_ADDR_WIDTH-1:0] rreq_wbuffer_addr;
    wire [WBUFFER_ADDR_WIDTH-1:0] wreq_wbuffer_addr;

    wire [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] rreq_dram_addr;
    wire [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] wreq_dram_addr;

    wire [SRAM_READ_META_WIDTH-1:0] rreq_meta;

    wire [DRAM_BUCKET_ADDR_WIDTH-1:0] rreq_dram_bucket_addr;
    wire [DRAM_BUCKET_ADDR_WIDTH-1:0] wreq_dram_bucket_addr;

    assign {wreq_dram_addr, wreq_wbuffer_addr} = wreq_reg;
    assign {rreq_meta, rreq_dram_addr, rreq_wbuffer_addr} = rreq_reg;
    assign rreq_dram_bucket_addr = rreq_dram_addr[21:6];
    assign wreq_dram_bucket_addr = wreq_dram_addr[21:6];
    assign read_meta_out = {rreq_dram_bucket_addr, rreq_meta};

    always @(*) begin
        if (state == READ) begin
            wbuffer_addr = rreq_wbuffer_addr;
            dram_addr = rreq_dram_addr;
        end
        else if (state == WRITE) begin
            wbuffer_addr = wreq_wbuffer_addr;
            dram_addr = wreq_dram_addr;
        end
        else begin
            wbuffer_addr = 0;
            dram_addr = 0;
        end
    end

    assign read_wbuffer_hit
        = wbuffer_valid_map[rreq_wbuffer_addr] && (wbuffer_id_map[rreq_wbuffer_addr] == rreq_dram_bucket_addr);
    assign write_invalid
        = (~wbuffer_valid_map[wreq_wbuffer_addr]) || (wbuffer_id_map[wreq_wbuffer_addr] != wreq_dram_bucket_addr);

    assign req_type = (state == WRITE);
    assign wbuffer_read = (state == READ) ? (read_req_rd && read_wbuffer_hit) : ((state == WRITE) ? ((~write_invalid) && write_req_rd) : 0);

    always @(*) begin
        if (state == IDLE) begin
            req_valid = 0;
        end
        else if (state == READ) begin
            req_valid = ((~read_wbuffer_hit) && read_req_rd);
        end
        else begin
            req_valid = ((~write_invalid) && write_req_rd);
        end
    end

    always @(*) begin
        if (~rreq_reg_valid) begin
            read_req_rd = 1;
        end
        else begin
            if (state == READ) begin
                if (read_wbuffer_hit) begin
                    read_req_rd = req_out_rd && wbuffer_read_rd && read_meta_wbuffer_rd;
                end
                else begin
                    read_req_rd = req_out_rd && read_meta_dram_rd;
                end
            end
            else begin
                read_req_rd = 0;
            end
        end

        if (~wreq_reg_valid) begin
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
            wreq_reg_valid <= #TCQ 0;
            rreq_reg_valid <= #TCQ 0;
            running <= #TCQ 0;
        end
        else begin
            running <= #TCQ 1;
            if (read_req_rd) begin
                if (read_req_valid) begin
                    rreq_reg_valid <= #TCQ 1;
                    rreq_reg <= #TCQ read_req_in;
                end
                else begin
                    rreq_reg_valid <= #TCQ 0;
                end
            end
            if (write_req_rd) begin
                if (write_req_valid) begin
                    wreq_reg_valid <= #TCQ 1;
                    wreq_reg <= #TCQ write_req_in;
                end
                else begin
                    wreq_reg_valid <= #TCQ 0;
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
                        end
                        else if (write_req_valid) begin
                            state <= #TCQ WRITE;
                        end
                    end
                end
                READ: begin
                    if (read_req_rd) begin
                        if (read_req_valid) begin
                            state <= #TCQ READ;
                            if (BATCH_SIZE > 1) begin
                                cnt <= #TCQ cnt + 1;
                            end
                        end
                        else if ((cnt == BATCH_SIZE-1) && (write_req_valid || wreq_reg_valid)) begin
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
                        if ((cnt == BATCH_SIZE-1) && (read_req_valid || rreq_reg_valid)) begin
                            state <= #TCQ READ;
                            cnt <= #TCQ 0;
                        end
                        else if (write_req_valid) begin
                            state <= #TCQ WRITE;
                            if (BATCH_SIZE > 1) begin
                                cnt <= #TCQ cnt + 1;
                            end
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
