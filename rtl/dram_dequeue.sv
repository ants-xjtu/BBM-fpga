`timescale 1ns / 1ps

module dram_dequeue #(
    parameter CELL_DATA_WIDTH = 4096,
    parameter PORT_NUM = 16,
    parameter PORT_WIDTH = 4,
    parameter CELL_NUM_WIDTH = 5,
    parameter DRAM_BUCKET_ADDR_WIDTH = 16,
    parameter HBM_ADDR_WIDTH_PER_AXI_PORT = 23,
    parameter WBUFFER_ADDR_WIDTH = 8,
    parameter CELL_ID_WIDTH = 64,
    parameter PREFETCH_ADDR_WIDTH = 10,
    parameter PACKED_CELL_NUM = 30,
    parameter TCQ = 1
) (
    // clock and reset
    input clk,
    input rst_n,
    // dram dequeue
    input dram_read_en,
    input [PORT_WIDTH-1:0] dram_dequeue_port,
    input [CELL_NUM_WIDTH-1:0] dram_dequeue_cell_num,
    input [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_dequeue_bucket,
    input [WBUFFER_ADDR_WIDTH-1:0] dram_dequeue_wbuffer,
    input [CELL_ID_WIDTH-1:0] dram_dequeue_cell_id,
    input [PREFETCH_ADDR_WIDTH-1:0] dram_dequeue_prefetch_buffer,
    output dram_dequeue,
    // dram read req
    output reg rd_en, // need reset
    output [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] rd_dram_addr,
    output [WBUFFER_ADDR_WIDTH-1:0] rd_wbuffer_addr,
    output reg [PREFETCH_ADDR_WIDTH-1:0] rd_prefetch_addr = 0,
    output reg [CELL_ID_WIDTH-1:0] rd_cell_id = 0,
    input rreq_rd,
    // running
    output reg running // need reset
);

    // internal reg
    // need reset
    reg [CELL_NUM_WIDTH-1:0] cnt;
    reg idle;
    // do not need reset
    reg [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_dequeue_dram_bucket_addr_reg = 0;
    reg [WBUFFER_ADDR_WIDTH-1:0] dram_dequeue_wbuffer_addr_reg = 0;

    assign rd_dram_addr = {dram_dequeue_dram_bucket_addr_reg, cnt, 1'b0};
    assign rd_wbuffer_addr = dram_dequeue_wbuffer_addr_reg + cnt;

    assign dram_read_rd = rreq_rd;
    assign dram_dequeue = (cnt == PACKED_CELL_NUM - 1) && rd_en && rreq_rd;

    always @(posedge clk) begin
        if (~rst_n) begin
            rd_en <= #TCQ 0;
            running <= #TCQ 0;
            cnt <= #TCQ 0;
            idle <= #TCQ 1;
        end
        else begin
            running <= #TCQ 1;
            if (rreq_rd && rd_en) begin
                cnt <= #TCQ cnt + 1;
                if (cnt == PACKED_CELL_NUM - 1) begin
                    cnt <= #TCQ 0;
                end
            end

            if (dram_read_rd) begin
                if (dram_read_en) begin
                    rd_en <= #TCQ 1;
                    if (idle || (~idle && cnt == PACKED_CELL_NUM - 1)) begin
                        dram_dequeue_dram_bucket_addr_reg <= #TCQ dram_dequeue_bucket;
                        dram_dequeue_wbuffer_addr_reg <= #TCQ dram_dequeue_wbuffer;
                        idle <= #TCQ 0;
                    end
                    rd_prefetch_addr <= #TCQ dram_dequeue_prefetch_buffer;
                    rd_cell_id <= #TCQ dram_dequeue_cell_id;
                end
                else begin
                    idle <= #TCQ 1;
                    cnt <= #TCQ 0;
                    rd_en <= #TCQ 0;
                end
            end
        end
    end

endmodule