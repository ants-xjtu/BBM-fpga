`timescale 1ns / 1ps

module split_request #(
    parameter BATCH_SIZE = 16,
    parameter AXI_PORT_NUM = 8,
    parameter HBM_ADDR_WIDTH_PER_AXI_PORT = 23,
    parameter DRAM_BUCKET_ADDR_WIDTH = 14,
    parameter WBUFFER_ADDR_WIDTH = 8,
    parameter PREFETCH_ADDR_WIDTH = 9,
    parameter BATCH_PREFETCH_ADDR_WIDTH = 144,
    localparam AXI_REQ_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + 1,
    parameter TCQ = 1
) (
    // clock and reset
    input clk,
    input rst_n,
    // req in
    input wbuffer_hit,
    input req_valid_in,
    output req_rd_in,
    input [DRAM_BUCKET_ADDR_WIDTH-1:0] req_bucket_addr_in,
    input [WBUFFER_ADDR_WIDTH-1:0] req_wbuffer_addr_in,
    input req_type_in,
    input [BATCH_PREFETCH_ADDR_WIDTH-1:0] req_batch_prefetch_addr,
    // req out
    output req_valid_out,
    output wbuffer_read_en,
    output read_meta_dram_valid,
    output read_meta_wbuffer_valid,
    output req_type_out,
    input req_rd_out,
    output [WBUFFER_ADDR_WIDTH-1:0] req_wbuffer_addr_out,
    output [DRAM_BUCKET_ADDR_WIDTH-1:0] req_bucket_addr_out,
    output [$clog2(BATCH_SIZE)-1:0] cnt,
    output [AXI_REQ_WIDTH-1:0] req_out,
    output [PREFETCH_ADDR_WIDTH-1:0] req_prefetch_addr_out,
    // start signal
    output reg running
);
    
    localparam SLOT_IDX_NUM = BATCH_SIZE / AXI_PORT_NUM;
    localparam SLOT_IDX_WIDTH = (SLOT_IDX_NUM <= 1) ? 1 : $clog2(SLOT_IDX_NUM);
    localparam PORT_SEL_WIDTH = (AXI_PORT_NUM <= 1) ? 1 : $clog2(AXI_PORT_NUM);
    localparam ADDR_ALIGN_WIDTH = 4;
    localparam ADDR_PREFIX_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT - PORT_SEL_WIDTH - DRAM_BUCKET_ADDR_WIDTH
        - SLOT_IDX_WIDTH - ADDR_ALIGN_WIDTH;

    // internal reg
    reg [$clog2(BATCH_SIZE)-1:0] batch_cnt;
    reg req_valid_reg;
    reg [WBUFFER_ADDR_WIDTH-1:0] req_wbuffer_addr_reg;
    reg [DRAM_BUCKET_ADDR_WIDTH-1:0] req_bucket_addr_reg;
    reg req_type_reg;
    reg wbuffer_hit_reg;
    reg [BATCH_PREFETCH_ADDR_WIDTH-1:0] req_batch_prefetch_addr_reg;

    wire req_rd;
    wire [SLOT_IDX_WIDTH-1:0] slot_idx;
    wire [PORT_SEL_WIDTH-1:0] port_sel;

    assign cnt = batch_cnt;
    assign req_wbuffer_addr_out = req_wbuffer_addr_reg + cnt;
    assign req_bucket_addr_out = req_bucket_addr_reg;
    assign req_type_out = req_type_reg;
    assign slot_idx = batch_cnt / AXI_PORT_NUM;
    assign port_sel = batch_cnt % AXI_PORT_NUM;
    assign req_out = {
        port_sel,
        {ADDR_PREFIX_WIDTH{1'b0}},
        req_bucket_addr_reg,
        slot_idx,
        {ADDR_ALIGN_WIDTH{1'b0}},
        req_type_reg
    };
    assign req_prefetch_addr_out = req_batch_prefetch_addr_reg[batch_cnt*PREFETCH_ADDR_WIDTH+:PREFETCH_ADDR_WIDTH];

    assign req_valid_out = req_valid_reg & (~(req_type_reg ^ wbuffer_hit_reg));
    assign req_rd = (~req_valid_out) || req_rd_out;
    
    assign wbuffer_read_en = req_valid_reg && wbuffer_hit_reg && req_rd;
    assign read_meta_dram_valid = req_valid_reg & (~req_type_reg) & (~wbuffer_hit_reg) & req_rd;
    assign read_meta_wbuffer_valid = req_valid_reg & (~req_type_reg) & (wbuffer_hit_reg);

    assign req_rd_in = (req_valid_out) ? (req_rd_out && (batch_cnt == BATCH_SIZE - 1)) 
        : ((wbuffer_read_en) ? (batch_cnt == BATCH_SIZE-1) : 1'b1);

    always @(posedge clk) begin
        if (~rst_n) begin
            running <= #TCQ 0;
        end
        else begin
            running <= #TCQ 1;
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            batch_cnt <= #TCQ 0;
            req_valid_reg <= #TCQ 0;
        end
        else begin
            if (req_rd_in) begin
                if (req_valid_in) begin
                    req_valid_reg <= #TCQ 1;
                    req_wbuffer_addr_reg <= #TCQ req_wbuffer_addr_in;
                    req_bucket_addr_reg <= #TCQ req_bucket_addr_in;
                    req_type_reg <= #TCQ req_type_in;
                    wbuffer_hit_reg <= #TCQ wbuffer_hit;
                    req_batch_prefetch_addr_reg <= #TCQ req_batch_prefetch_addr;
                end
                else begin
                    req_valid_reg <= #TCQ 0;
                end
            end

            if (req_valid_out) begin
                if (req_rd_out) begin
                    batch_cnt <= #TCQ batch_cnt + 1;
                end
            end
            else if (wbuffer_read_en) begin
                batch_cnt <= #TCQ batch_cnt + 1;
            end
        end
    end

endmodule
