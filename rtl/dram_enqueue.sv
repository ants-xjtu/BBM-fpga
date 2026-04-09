`timescale 1ns / 1ps

module dram_enqueue #(
    parameter CELL_DATA_WIDTH = 4096,
    parameter PORT_WIDTH = 3,
    parameter CELL_NUM_WIDTH = 5,
    parameter DRAM_BUCKET_ADDR_WIDTH = 14,
    parameter HBM_ADDR_WIDTH_PER_AXI_PORT = 23,
    parameter WBUFFER_ADDR_WIDTH = 7,
    parameter PACKED_CELL_NUM = 16,
    localparam PD_META_WIDTH = PORT_WIDTH + CELL_NUM_WIDTH + DRAM_BUCKET_ADDR_WIDTH,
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
    output reg [CELL_DATA_WIDTH-1:0] cell_write_out = 0, // do not need reset
    output reg wr_en, // need reset
    output [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] wr_dram_addr,
    output [WBUFFER_ADDR_WIDTH-1:0] wr_wbuffer_addr,
    // dram enqueue
    output dram_enqueue,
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
    reg [CELL_NUM_WIDTH-1:0] cnt;
    reg idle;
    // do not need reset
    reg [DRAM_BUCKET_ADDR_WIDTH-1:0] next_dram_bucket_addr_reg = 0;
    reg [PORT_WIDTH-1:0] dram_enqueue_port_reg = 0;
    reg [WBUFFER_ADDR_WIDTH-1:0] dram_enqueue_wbuffer_reg;
    reg [WBUFFER_ADDR_WIDTH-1:0] next_wbuffer_addr_reg;

    always @(posedge clk) begin
        if (~rst_n) begin
            running <= #TCQ 0;
        end
        else begin
            running <= #TCQ 1;
        end
    end

    assign wr_dram_addr = {next_dram_bucket_addr_reg, cnt, 1'b0};
    assign alloc_dram_bucket = (cnt == 0) && wr_en;
    assign wr_wbuffer_addr = next_wbuffer_addr_reg;

    assign dram_enqueue = wr_en && (cnt == PACKED_CELL_NUM - 1);
    assign dram_enqueue_cell_num = PACKED_CELL_NUM;
    assign dram_enqueue_port = dram_enqueue_port_reg;
    assign dram_enqueue_bucket = next_dram_bucket_addr_reg;
    assign dram_enqueue_wbuffer = dram_enqueue_wbuffer_reg;
    assign next_rank = current_rank;

    integer i;
    always @(posedge clk) begin
        if (~rst_n) begin
            wr_en <= #TCQ 0;
            cnt <= #TCQ 0;
            idle <= #TCQ 1;
        end
        else begin
            if (wr_en) begin
                cnt <= #TCQ cnt + 1;
                if (cnt == PACKED_CELL_NUM-1) begin
                    cnt <= #TCQ 0;
                end
            end

            if (dram_write_en) begin
                wr_en <= #TCQ 1;
                if (idle || (~idle && cnt == PACKED_CELL_NUM - 1)) begin
                    next_dram_bucket_addr_reg <= #TCQ next_dram_bucket_addr;
                    dram_enqueue_port_reg <= #TCQ cell_sram_to_dram_port;
                    dram_enqueue_wbuffer_reg <= #TCQ next_wbuffer_addr;
                    idle <= #TCQ 0;
                end
                cell_write_out <= #TCQ cell_sram_to_dram;
            end
            else begin
                cnt <= #TCQ 0;
                idle <= #TCQ 1;
                wr_en <= #TCQ 0;
            end
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
        end
        else begin
            if (dram_write_en) begin
                next_wbuffer_addr_reg <= #TCQ next_wbuffer_addr;
            end
        end
    end

    assign alloc_wbuffer = dram_write_en;

endmodule