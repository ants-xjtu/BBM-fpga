`timescale 1ns / 1ps

module read_first_scheduler #(
    parameter WBUFFER_ADDR_WIDTH = 6,
    parameter HBM_ADDR_WIDTH_PER_AXI_PORT = 23,
    parameter DRAM_BUCKET_ADDR_WIDTH = 18,
    parameter PREFETCH_ADDR_WIDTH = 9,
    parameter CELL_ID_WIDTH = 64,
    parameter BATCH_SIZE = 1,
    parameter CELL_NUM_WIDTH = 5,
    parameter TCQ = 1,
    parameter RANK_WIDTH = 16,
    localparam SRAM_READ_META_WIDTH = PREFETCH_ADDR_WIDTH + CELL_ID_WIDTH,
    localparam DRAM_READ_META_WIDTH = SRAM_READ_META_WIDTH + DRAM_BUCKET_ADDR_WIDTH,
    localparam READ_REQ_WIDTH = SRAM_READ_META_WIDTH + HBM_ADDR_WIDTH_PER_AXI_PORT,
    localparam WRITE_REQ_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + WBUFFER_ADDR_WIDTH + RANK_WIDTH,
    localparam WBUFFER_SIZE = 1 << WBUFFER_ADDR_WIDTH
) (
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
    output [WBUFFER_ADDR_WIDTH-1:0] wbuffer_addr,
    output [RANK_WIDTH-1:0] wbuffer_rank,
    output [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] dram_addr,
    output last_write_cell,
    output [DRAM_READ_META_WIDTH-1:0] read_meta_out,
    output reg req_valid,
    output req_type,
    input req_out_rd,
    // start signal
    output reg running // need reset
    );

    localparam READ = 1'b0;
    localparam WRITE = 1'b1;

    // internal reg
    // need reset
    reg wreq_reg_valid;
    reg rreq_reg_valid;
    reg [CELL_NUM_WIDTH-1:0] cnt;
    reg last_tx_done;
    reg last_sched_req_type;
    // do not need reset
    reg [WRITE_REQ_WIDTH-1:0] wreq_reg = 0;
    reg [READ_REQ_WIDTH-1:0] rreq_reg = 0;

    wire [WBUFFER_ADDR_WIDTH-1:0] wreq_wbuffer_addr;

    wire [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] rreq_dram_addr;
    wire [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] wreq_dram_addr;

    wire [SRAM_READ_META_WIDTH-1:0] rreq_meta;

    wire [DRAM_BUCKET_ADDR_WIDTH-1:0] rreq_dram_bucket_addr;
    wire [DRAM_BUCKET_ADDR_WIDTH-1:0] wreq_dram_bucket_addr;

    assign {wbuffer_rank, wreq_dram_addr, wreq_wbuffer_addr} = wreq_reg;
    assign {rreq_meta, rreq_dram_addr} = rreq_reg;
    assign rreq_dram_bucket_addr = rreq_dram_addr[21:6];
    assign wreq_dram_bucket_addr = wreq_dram_addr[21:6];

    reg sched_req_type;

    // output
    assign req_type = sched_req_type;
    assign dram_addr = (req_type == READ) ? rreq_dram_addr : wreq_dram_addr;
    assign wbuffer_addr = (req_type == WRITE) ? wreq_wbuffer_addr : 0;
    assign last_write_cell = (req_type == WRITE) && (cnt == BATCH_SIZE-1);
    assign read_meta_out = {rreq_dram_bucket_addr, rreq_meta};

    always @(*) begin
        if (~rreq_reg_valid) begin
            read_req_rd = 1;
        end
        else begin
            read_req_rd = (req_type == READ) && req_out_rd;
        end

        if (~wreq_reg_valid) begin
            write_req_rd = 1;
        end
        else begin
            write_req_rd = (req_type == WRITE) && req_out_rd;
        end
    end

    // sched next req
    always @(*) begin
        sched_req_type = 0;
        req_valid = 0;

        if (last_tx_done) begin
            if (rreq_reg_valid) begin
                sched_req_type = READ;
                req_valid = 1;
            end
            else if (wreq_reg_valid) begin
                sched_req_type = WRITE;
                req_valid = 1;
            end
        end
        else begin
            sched_req_type = last_sched_req_type;
            req_valid = 1;
        end
    end

    // fetch next req
    always @(posedge clk) begin
        if (~rst_n) begin
            wreq_reg_valid <= #TCQ 0;
            rreq_reg_valid <= #TCQ 0;
            last_tx_done <= #TCQ 1;
            last_sched_req_type <= #TCQ 0;
            cnt <= #TCQ 0;
            running <= #TCQ 0;
        end
        else begin
            running <= #TCQ 1;
            if (req_valid) begin
                last_sched_req_type <= #TCQ sched_req_type;
                if (req_out_rd) begin
                    cnt <= #TCQ cnt + 1;
                    if (cnt == BATCH_SIZE - 1) begin
                        last_tx_done <= #TCQ 1;
                        cnt <= #TCQ 0;
                    end
                    else begin
                        last_tx_done <= #TCQ 0;
                    end
                end
            end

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

endmodule
