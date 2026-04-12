`timescale 1ns / 1ps

module dram_dequeue #(
    parameter PORT_WIDTH = 3,
    parameter CELL_NUM_WIDTH = 5,
    parameter DRAM_BUCKET_ADDR_WIDTH = 14,
    parameter PREFETCH_ADDR_WIDTH = 9,
    parameter PACKED_CELL_NUM = 8,
    parameter WBUFFER_ADDR_WIDTH = 4,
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
    // dram read req
    output reg dram_dequeue,
    output [PORT_WIDTH-1:0] dram_dequeue_port_out,
    output [WBUFFER_ADDR_WIDTH-1:0] dram_dequeue_wbuffer_out,
    output [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_dequeue_bucket_out,
    output [PREFETCH_ADDR_WIDTH*PACKED_CELL_NUM-1:0] batch_prefetch_addr,
    // running
    output reg running // need reset
);

    // internal reg
    // need reset
    reg [$clog2(PACKED_CELL_NUM)-1:0] batch_cnt;
    reg read_valid_reg;
    // do not need reset
    reg [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_dequeue_dram_bucket_addr_reg = 0;
    reg [PORT_WIDTH-1:0] dram_dequeue_port_reg;
    reg [WBUFFER_ADDR_WIDTH-1:0] dram_dequeue_wbuffer_reg;
    reg [PREFETCH_ADDR_WIDTH*PACKED_CELL_NUM-1:0] batch_prefetch_addr_reg;

    assign batch_prefetch_addr = batch_prefetch_addr_reg;

    always @(posedge clk) begin
        if (~rst_n) begin
            batch_cnt <= #TCQ 0;
        end
        else begin
            if (dram_read_en) begin
                batch_cnt <= #TCQ batch_cnt + 1;
                batch_prefetch_addr_reg[batch_cnt*PREFETCH_ADDR_WIDTH+:PREFETCH_ADDR_WIDTH] <= #TCQ dram_dequeue_prefetch_buffer;
            end
        end
    end

    assign dram_dequeue_port_out = dram_dequeue_port_reg;
    assign dram_dequeue_bucket_out = dram_dequeue_dram_bucket_addr_reg;
    assign dram_dequeue_wbuffer_out = dram_dequeue_wbuffer_reg;

    always @(posedge clk) begin
        if (~rst_n) begin
            read_valid_reg <= #TCQ 0;
            running <= #TCQ 0;
        end
        else begin
            running <= #TCQ 1;

            if (dram_read_en) begin
                read_valid_reg <= #TCQ 1;
                if (batch_cnt == 0) begin
                    dram_dequeue_dram_bucket_addr_reg <= #TCQ dram_dequeue_bucket;
                    dram_dequeue_port_reg <= #TCQ dram_dequeue_port;
                    dram_dequeue_wbuffer_reg <= #TCQ dram_dequeue_wbuffer;
                end
                
                if (batch_cnt == PACKED_CELL_NUM - 1) begin
                    dram_dequeue <= #TCQ 1;
                end
                else begin
                    dram_dequeue <= #TCQ 0;
                end
            end
            else begin
                read_valid_reg <= #TCQ 0;
                dram_dequeue <= #TCQ 0;
            end
        end
    end

endmodule
