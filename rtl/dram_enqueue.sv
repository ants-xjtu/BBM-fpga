`timescale 1ns / 1ps

module dram_enqueue #(
    parameter CELL_DATA_WIDTH = 4096,
    parameter PORT_NUM = 16,
    parameter PORT_WIDTH = 4,
    parameter CELL_NUM_WIDTH = 5,
    parameter DRAM_BUCKET_ADDR_WIDTH = 16,
    parameter HBM_ADDR_WIDTH_PER_AXI_PORT = 23,
    parameter WBUFFER_ADDR_WIDTH = 8,
    parameter PACKED_CELL_NUM = 30,
    parameter TCQ = 1
) (
    // clock and reset
    input clk,
    input rst_n,
    // cell in
    input dram_write_en,
    output dram_write_rd,
    input [CELL_DATA_WIDTH-1:0] cell_sram_to_dram,
    input [PORT_WIDTH-1:0] cell_sram_to_dram_port,
    // dram bucket addr alloc
    input [DRAM_BUCKET_ADDR_WIDTH-1:0] next_dram_bucket_addr,
    output alloc_dram_bucket,
    // data to wbuffer
    output reg [CELL_DATA_WIDTH-1:0] cell_write_out = 0, // do not need reset
    output reg wr_en, // need reset
    output [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] wr_dram_addr,
    input [WBUFFER_ADDR_WIDTH-1:0] next_wbuffer_addr,
    input wr_rd,
    // dram enqueue
    output dram_enqueue,
    output [PORT_WIDTH-1:0] dram_enqueue_port,
    output [CELL_NUM_WIDTH-1:0] dram_enqueue_cell_num,
    output [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_enqueue_bucket,
    output [WBUFFER_ADDR_WIDTH-1:0] dram_enqueue_wbuffer,
    // start signal
    output reg running // need reset
);

    // internal reg
    // need reset
    reg [CELL_NUM_WIDTH-1:0] cnt;
    reg idle;
    // do not need reset
    reg [DRAM_BUCKET_ADDR_WIDTH-1:0] next_dram_bucket_addr_reg = 0;
    reg [WBUFFER_ADDR_WIDTH-1:0] next_wbuffer_addr_reg = 0;
    reg [PORT_WIDTH-1:0] dram_enqueue_port_reg = 0;

    assign dram_enqueue_port = dram_enqueue_port_reg;
    assign dram_enqueue_cell_num = PACKED_CELL_NUM;
    assign dram_enqueue_bucket = next_dram_bucket_addr_reg;
    assign dram_enqueue_wbuffer = next_wbuffer_addr_reg;

    assign wr_dram_addr = {next_dram_bucket_addr_reg, cnt, 1'b0};

    assign dram_write_rd = wr_rd;
    assign dram_enqueue = (cnt == PACKED_CELL_NUM - 1) && wr_en && wr_rd;
    assign alloc_dram_bucket = (cnt == 0) && wr_en && wr_rd;

    integer i;
    always @(posedge clk) begin
        if (~rst_n) begin
            wr_en <= #TCQ 0;
            running <= #TCQ 0;
            cnt <= #TCQ 0;
            idle <= #TCQ 1;
        end
        else begin
            running <= #TCQ 1;
            if (wr_en && wr_rd) begin
                cnt <= #TCQ cnt + 1;
                if (cnt == PACKED_CELL_NUM-1) begin
                    cnt <= #TCQ 0;
                end
            end

            if (dram_write_rd) begin
                if (dram_write_en) begin
                    wr_en <= #TCQ 1;
                    if (idle || (~idle && cnt == PACKED_CELL_NUM - 1)) begin
                        next_dram_bucket_addr_reg <= #TCQ next_dram_bucket_addr;
                        next_wbuffer_addr_reg <= #TCQ next_wbuffer_addr;
                        dram_enqueue_port_reg <= #TCQ cell_sram_to_dram_port; 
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
    end

endmodule