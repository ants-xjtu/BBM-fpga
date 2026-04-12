`timescale 1ns / 1ps

module dram_enqueue #(
    parameter CELL_DATA_WIDTH = 4096,
    parameter PORT_WIDTH = 3,
    parameter CELL_NUM_WIDTH = 5,
    parameter DRAM_BUCKET_ADDR_WIDTH = 14,
    parameter WBUFFER_ADDR_WIDTH = 7,
    parameter PACKED_CELL_NUM = 16,
    localparam PD_META_WIDTH = PORT_WIDTH + CELL_NUM_WIDTH + DRAM_BUCKET_ADDR_WIDTH,
    parameter TCQ = 1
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
    output [CELL_DATA_WIDTH*PACKED_CELL_NUM-1:0] batch_data_out,
    // dram enqueue
    output reg dram_enqueue,
    output [PORT_WIDTH-1:0] dram_enqueue_port,
    output [CELL_NUM_WIDTH-1:0] dram_enqueue_cell_num,
    output [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_enqueue_bucket,
    output [WBUFFER_ADDR_WIDTH-1:0] dram_enqueue_wbuffer,
    // start signal
    output reg running // need reset
);

    // internal reg
    // need reset
    reg [$clog2(PACKED_CELL_NUM)-1:0] batch_cnt;
    reg write_data_valid_reg;
    // do not need reset
    reg [DRAM_BUCKET_ADDR_WIDTH-1:0] next_dram_bucket_addr_reg = 0;
    reg [PORT_WIDTH-1:0] dram_enqueue_port_reg = 0;
    reg [WBUFFER_ADDR_WIDTH-1:0] dram_enqueue_wbuffer_reg;
    reg [WBUFFER_ADDR_WIDTH-1:0] next_wbuffer_addr_reg;
    reg [CELL_DATA_WIDTH*PACKED_CELL_NUM-1:0] batch_data_reg;

    always @(posedge clk) begin
        if (~rst_n) begin
            running <= #TCQ 0;
        end
        else begin
            running <= #TCQ 1;
        end
    end

    assign alloc_dram_bucket = (batch_cnt == 0) && dram_write_en;
    assign alloc_wbuffer = (batch_cnt == 0) && dram_write_en;

    assign batch_data_out = batch_data_reg;

    always @(posedge clk) begin
        if (~rst_n) begin
            batch_cnt <= #TCQ 0;
        end
        else begin
            if (dram_write_en) begin
                batch_cnt <= #TCQ batch_cnt + 1;
                batch_data_reg[batch_cnt*CELL_DATA_WIDTH +: CELL_DATA_WIDTH] <= #TCQ cell_sram_to_dram;
            end
        end
    end

    assign dram_enqueue_cell_num = PACKED_CELL_NUM;
    assign dram_enqueue_port = dram_enqueue_port_reg;
    assign dram_enqueue_bucket = next_dram_bucket_addr_reg;
    assign dram_enqueue_wbuffer = dram_enqueue_wbuffer_reg;

    integer i;
    always @(posedge clk) begin
        if (~rst_n) begin
            write_data_valid_reg <= #TCQ 0;
            dram_enqueue <= #TCQ 0;
        end
        else begin
            if (dram_write_en) begin
                write_data_valid_reg <= #TCQ 1;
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
                write_data_valid_reg <= #TCQ 0;
                dram_enqueue <= #TCQ 0;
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

endmodule
