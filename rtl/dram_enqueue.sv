`timescale 1ns / 1ps

module dram_enqueue #(
    parameter CELL_DATA_WIDTH = 4096,
    parameter PORT_WIDTH = 3,
    parameter CELL_NUM_WIDTH = 5,
    parameter DRAM_BUCKET_ADDR_WIDTH = 14,
    parameter WBUFFER_ADDR_WIDTH = 8,
    parameter PACKED_CELL_NUM = 16,
    parameter TCQ = 1,
    parameter RANK_WIDTH = 16
) (
    // clock and reset
    input clk,
    input rst_n,
    // cell in
    input dram_write_en,
    input [CELL_DATA_WIDTH-1:0] cell_sram_to_dram,
    input [PORT_WIDTH-1:0] cell_sram_to_dram_port,
    // dram bucket addr alloc
    input [DRAM_BUCKET_ADDR_WIDTH-1:0] next_dram_bucket_addr,
    output alloc_dram_bucket,
    // wbuffer alloc
    input [WBUFFER_ADDR_WIDTH-1:0] next_wbuffer_addr,
    output alloc_wbuffer,
    // data to wbuffer
    output reg [CELL_DATA_WIDTH-1:0] cell_write_to_dram,
    output reg cell_write_en,
    output reg [WBUFFER_ADDR_WIDTH-1:0] cell_write_wbuffer_addr,
    // dram enqueue
    output reg dram_enqueue,
    output [PORT_WIDTH-1:0] dram_enqueue_port,
    output [CELL_NUM_WIDTH-1:0] dram_enqueue_cell_num,
    output [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_enqueue_bucket,
    output [WBUFFER_ADDR_WIDTH-1:0] dram_enqueue_wbuffer,
    // start signal
    output reg running, // need reset
    input [RANK_WIDTH-1:0] current_rank,
    output [RANK_WIDTH-1:0] next_rank
);

    // internal reg
    // need reset
    reg [$clog2(PACKED_CELL_NUM)-1:0] batch_cnt;
    // do not need reset
    reg [DRAM_BUCKET_ADDR_WIDTH-1:0] next_dram_bucket_addr_reg = 0;
    reg [PORT_WIDTH-1:0] dram_enqueue_port_reg = 0;
    reg [WBUFFER_ADDR_WIDTH-1:0] dram_enqueue_wbuffer_reg;

    always @(posedge clk) begin
        if (~rst_n) begin
            running <= #TCQ 0;
        end
        else begin
            running <= #TCQ 1;
        end
    end

    assign alloc_dram_bucket = (batch_cnt == 0) && dram_write_en;
    assign alloc_wbuffer = dram_write_en;

    always @(posedge clk) begin
        if (dram_write_en) begin
            cell_write_to_dram <= #TCQ cell_sram_to_dram;
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            batch_cnt <= #TCQ 0;
            cell_write_en <= #TCQ 0;
        end
        else begin
            if (dram_write_en) begin
                batch_cnt <= #TCQ batch_cnt + 1;
                cell_write_en <= #TCQ 1;
                cell_write_wbuffer_addr <= #TCQ next_wbuffer_addr;
            end
            else begin
                cell_write_en <= #TCQ 0;
            end
        end
    end

    assign dram_enqueue_cell_num = PACKED_CELL_NUM;
    assign dram_enqueue_port = dram_enqueue_port_reg;
    assign dram_enqueue_bucket = next_dram_bucket_addr_reg;
    assign dram_enqueue_wbuffer = dram_enqueue_wbuffer_reg;
    assign next_rank = current_rank;

    integer i;
    always @(posedge clk) begin
        if (~rst_n) begin
            dram_enqueue <= #TCQ 0;
        end
        else begin
            if (dram_write_en) begin
                if (batch_cnt == 0) begin
                    next_dram_bucket_addr_reg <= #TCQ next_dram_bucket_addr;
                    dram_enqueue_port_reg <= #TCQ cell_sram_to_dram_port;
                    dram_enqueue_wbuffer_reg <= #TCQ next_wbuffer_addr;
                end
                if (batch_cnt == PACKED_CELL_NUM - 1) begin
                    dram_enqueue <= #TCQ 1;
                end
                else begin
                    dram_enqueue <= #TCQ 0;
                end
            end
            else begin
                dram_enqueue <= #TCQ 0;
            end
        end
    end

endmodule