`timescale 1ns / 1ps

module prefetch_buffer_enqueue #(
    parameter CELL_DATA_WIDTH = 4096,
    parameter PREFETCH_ADDR_WIDTH = 9,
    parameter CELL_ID_WIDTH = 64,
    parameter READ_DATA_FIFO_DEPTH = 64,
    localparam SRAM_READ_META_WIDTH = PREFETCH_ADDR_WIDTH + CELL_ID_WIDTH,
    parameter TCQ = 1
) (
    // clock and reset
    input clk,
    input rst_n,
    // cell from sram
    input [CELL_DATA_WIDTH-1:0] sram_read_data_in,
    input [SRAM_READ_META_WIDTH-1:0] sram_read_meta_in,
    input sram_read_to_tx_in,
    output sram_read_to_tx_rd_in,
    // cell from dram
    input [CELL_DATA_WIDTH-1:0] dram_read_data_in,
    input [SRAM_READ_META_WIDTH-1:0] dram_read_meta_in,
    input dram_read_to_tx_in,
    output dram_read_to_tx_rd_in,
    // cell out
    output [CELL_DATA_WIDTH-1:0] read_data_out,
    output [SRAM_READ_META_WIDTH-1:0] read_meta_out,
    output read_to_tx_out,
    input read_to_tx_rd_out,
    // credit
    output increase_cell_tx_fifo_credit,
    // start signal
    output reg running // need reset
);
    
    wire sram_read_data_rd_in;
    wire sram_read_meta_rd_in;
    assign sram_read_to_tx_rd_in = sram_read_data_rd_in & sram_read_meta_rd_in;

    wire dram_read_data_rd_in;
    wire dram_read_meta_rd_in;
    assign dram_read_to_tx_rd_in = dram_read_data_rd_in & dram_read_meta_rd_in;

    wire [CELL_DATA_WIDTH-1:0] sram_read_data_out;
    wire [SRAM_READ_META_WIDTH-1:0] sram_read_meta_out;
    wire sram_read_data_valid;
    wire sram_read_data_rd;
    wire sram_read_meta_valid;
    wire sram_read_meta_rd;
    wire sram_read_to_tx_rd_out;

    wire [CELL_DATA_WIDTH-1:0] dram_read_data_out;
    wire [SRAM_READ_META_WIDTH-1:0] dram_read_meta_out;
    wire dram_read_data_valid;
    wire dram_read_data_rd;
    wire dram_read_meta_valid;
    wire dram_read_meta_rd;
    wire dram_read_to_tx_rd_out;

    assign sram_read_data_rd = sram_read_data_valid & sram_read_meta_valid & sram_read_to_tx_rd_out;
    assign dram_read_data_rd = dram_read_data_valid & dram_read_meta_valid & dram_read_to_tx_rd_out;

    assign sram_read_meta_rd = sram_read_data_valid & sram_read_meta_valid & sram_read_to_tx_rd_out;
    assign dram_read_meta_rd = dram_read_data_valid & dram_read_meta_valid & dram_read_to_tx_rd_out;

    assign increase_cell_tx_fifo_credit = sram_read_data_rd;

    // start signal
    wire sram_read_data_running;
    wire sram_read_meta_running;
    wire dram_read_data_running;
    wire dram_read_meta_running;
    wire sram_cell_arbitrator_running;

    always @(posedge clk) begin
        if (~rst_n) begin
            running <= #TCQ 0;
        end
        else begin
            running <= #TCQ sram_read_data_running &
                sram_read_meta_running &
                dram_read_data_running &
                dram_read_meta_running &
                sram_cell_arbitrator_running;
        end
    end

    fwft_fifo #(
        .DATA_WIDTH(CELL_DATA_WIDTH),
        .DEPTH(READ_DATA_FIFO_DEPTH),
        .TCQ(TCQ)
    ) sram_read_data_fifo_i (
        .clk(clk),
        .rst_n(rst_n),
        .wdata(sram_read_data_in),
        .wdata_valid(sram_read_to_tx_in),
        .wdata_rd(sram_read_data_rd_in),
        .rdata(sram_read_data_out),
        .rdata_valid(sram_read_data_valid),
        .rdata_rd(sram_read_data_rd),
        .running(sram_read_data_running)
    );

    fwft_fifo #(
        .DATA_WIDTH(SRAM_READ_META_WIDTH),
        .DEPTH(READ_DATA_FIFO_DEPTH),
        .TCQ(TCQ)
    ) sram_read_meta_fifo_i (
        .clk(clk),
        .rst_n(rst_n),
        .wdata(sram_read_meta_in),
        .wdata_valid(sram_read_to_tx_in),
        .wdata_rd(sram_read_meta_rd_in),
        .rdata(sram_read_meta_out),
        .rdata_valid(sram_read_meta_valid),
        .rdata_rd(sram_read_meta_rd),
        .running(sram_read_meta_running)
    );

    fwft_fifo #(
        .DATA_WIDTH(CELL_DATA_WIDTH),
        .DEPTH(READ_DATA_FIFO_DEPTH),
        .TCQ(TCQ)
    ) dram_read_data_fifo_i (
        .clk(clk),
        .rst_n(rst_n),
        .wdata(dram_read_data_in),
        .wdata_valid(dram_read_to_tx_in),
        .wdata_rd(dram_read_data_rd_in),
        .rdata(dram_read_data_out),
        .rdata_valid(dram_read_data_valid),
        .rdata_rd(dram_read_data_rd),
        .running(dram_read_data_running)
    );

    fwft_fifo #(
        .DATA_WIDTH(SRAM_READ_META_WIDTH),
        .DEPTH(READ_DATA_FIFO_DEPTH),
        .TCQ(TCQ)
    ) dram_read_meta_fifo_i (
        .clk(clk),
        .rst_n(rst_n),
        .wdata(dram_read_meta_in),
        .wdata_valid(dram_read_to_tx_in),
        .wdata_rd(dram_read_meta_rd_in),
        .rdata(dram_read_meta_out),
        .rdata_valid(dram_read_meta_valid),
        .rdata_rd(dram_read_meta_rd),
        .running(dram_read_meta_running)
    );

    sram_cell_arbitrator #(
        .DATA_WIDTH(CELL_DATA_WIDTH),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .CELL_ID_WIDTH(CELL_ID_WIDTH),
        .TCQ(TCQ)
    ) sram_cell_arbitrator_i (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // port 1
        .rdata_in_0(sram_read_data_out),
        .read_meta_in_0(sram_read_meta_out),
        .rdata_valid_in_0(sram_read_data_valid & sram_read_meta_valid),
        .rdata_rd_in_0(sram_read_to_tx_rd_out),
        // port 2
        .rdata_in_1(dram_read_data_out),
        .read_meta_in_1(dram_read_meta_out),
        .rdata_valid_in_1(dram_read_data_valid & dram_read_meta_valid),
        .rdata_rd_in_1(dram_read_to_tx_rd_out),
        // output
        .rdata_out(read_data_out),
        .read_meta_out(read_meta_out),
        .rdata_valid_out(read_to_tx_out),
        .rdata_rd_out(read_to_tx_rd_out),
        // start signal
        .running(sram_cell_arbitrator_running)
    );

endmodule