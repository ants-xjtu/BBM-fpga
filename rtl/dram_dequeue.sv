`timescale 1ns / 1ps

module dram_dequeue #(
    parameter PORT_WIDTH = 3,
    parameter CELL_NUM_WIDTH = 5,
    parameter DRAM_BUCKET_ADDR_WIDTH = 14,
    parameter HBM_ADDR_WIDTH_PER_AXI_PORT = 23,
    parameter PREFETCH_ADDR_WIDTH = 9,
    parameter PACKED_CELL_NUM = 16,
    parameter WBUFFER_ADDR_WIDTH = 7,
    parameter TCQ = 1
) (
    // clock and reset
    input clk,
    input rst_n,
    // dram dequeue
    input dram_read_en,
    input [PORT_WIDTH-1:0] dram_dequeue_port,
    input [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_dequeue_bucket,
    input [PREFETCH_ADDR_WIDTH-1:0] dram_dequeue_prefetch_buffer,
    input [WBUFFER_ADDR_WIDTH-1:0] dram_dequeue_wbuffer,
    output dram_dequeue,
    output [PORT_WIDTH-1:0] dram_dequeue_port_out,
    // dram read req
    output reg rd_en, // need reset
    output [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] rd_dram_addr,
    output reg [PREFETCH_ADDR_WIDTH-1:0] rd_prefetch_addr = 0,
    output [WBUFFER_ADDR_WIDTH-1:0] rd_wbuffer_addr,
    // running
    output reg running // need reset
);

    // internal reg
    // need reset
    reg [$clog2(PACKED_CELL_NUM)-1:0] cnt;
    reg idle;
    // do not need reset
    reg [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_dequeue_dram_bucket_addr_reg = 0;
    reg [PORT_WIDTH-1:0] dram_dequeue_port_reg;
    reg [WBUFFER_ADDR_WIDTH-1:0] dram_dequeue_wbuffer_reg;

    assign rd_dram_addr = {dram_dequeue_dram_bucket_addr_reg, cnt, 1'b0};
    assign rd_wbuffer_addr = dram_dequeue_wbuffer_reg + cnt;

    assign dram_dequeue = (cnt == PACKED_CELL_NUM - 1) && rd_en;
    assign dram_dequeue_port_out = dram_dequeue_port_reg;

    always @(posedge clk) begin
        if (~rst_n) begin
            rd_en <= #TCQ 0;
            running <= #TCQ 0;
            cnt <= #TCQ 0;
            idle <= #TCQ 1;
        end
        else begin
            running <= #TCQ 1;
            if (rd_en) begin
                cnt <= #TCQ cnt + 1;
                if (cnt == PACKED_CELL_NUM - 1) begin
                    cnt <= #TCQ 0;
                end
            end

            if (dram_read_en) begin
                rd_en <= #TCQ 1;
                if (idle || (~idle && cnt == PACKED_CELL_NUM - 1)) begin
                    dram_dequeue_dram_bucket_addr_reg <= #TCQ dram_dequeue_bucket;
                    dram_dequeue_port_reg <= #TCQ dram_dequeue_port;
                    dram_dequeue_wbuffer_reg <= #TCQ dram_dequeue_wbuffer;
                    idle <= #TCQ 0;
                end
                rd_prefetch_addr <= #TCQ dram_dequeue_prefetch_buffer;
            end
            else begin
                idle <= #TCQ 1;
                cnt <= #TCQ 0;
                rd_en <= #TCQ 0;
            end
        end
    end

endmodule
