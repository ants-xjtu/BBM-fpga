`timescale 1ns / 1ps

module dram_cell_arbitrator #(
    parameter DATA_WIDTH = 4096,
    parameter PREFETCH_ADDR_WIDTH = 9,
    parameter DRAM_BUCKET_ADDR_WIDTH = 14,
    parameter BATCH_SIZE = 8,
    localparam DRAM_READ_META_WIDTH = DRAM_BUCKET_ADDR_WIDTH + PREFETCH_ADDR_WIDTH,
    parameter TCQ = 1
)(
    // clock and reset
    input clk,
    input rst_n,
    // port 1
    input [DATA_WIDTH*BATCH_SIZE-1:0] rdata_in_0,
    input [DRAM_READ_META_WIDTH-1:0] read_meta_in_0,
    input rdata_valid_in_0,
    output rdata_rd_in_0,
    // port 2
    input [DATA_WIDTH*BATCH_SIZE-1:0] rdata_in_1,
    input [DRAM_READ_META_WIDTH-1:0] read_meta_in_1,
    input rdata_valid_in_1,
    output rdata_rd_in_1,
    // output 
    output reg [DATA_WIDTH*BATCH_SIZE-1:0] rdata_out,
    output reg [DRAM_READ_META_WIDTH-1:0] read_meta_out,
    output rdata_valid_out,
    input rdata_rd_out,
    // start signal
    output reg running // need reset
    );

    // internal reg
    // need reset
    wire rdata_valid_0;
    wire rdata_valid_1;
    // do not need reset
    wire [DATA_WIDTH*BATCH_SIZE-1:0] rdata_0;
    wire [DRAM_READ_META_WIDTH-1:0] read_meta_0;
    wire [DATA_WIDTH*BATCH_SIZE-1:0] rdata_1;
    wire [DRAM_READ_META_WIDTH-1:0] read_meta_1;

    reg rdata_rd_0;
    reg rdata_rd_1;

    fwft_fifo #(
        .DATA_WIDTH(DATA_WIDTH + DRAM_READ_META_WIDTH),
        .DEPTH(2),
        .TYPE("distributed"),
        .TCQ(TCQ)
    ) read_data_skid_buffer_i_0 (
        .clk(clk),
        .rst_n(rst_n),
        .wdata({rdata_in_0, read_meta_in_0}),
        .wdata_valid(rdata_valid_in_0),
        .wdata_rd(rdata_rd_in_0),
        .rdata({rdata_0, read_meta_0}),
        .rdata_valid(rdata_valid_0),
        .rdata_rd(rdata_rd_0)
    );

    fwft_fifo #(
        .DATA_WIDTH(DATA_WIDTH + DRAM_READ_META_WIDTH),
        .DEPTH(2),
        .TYPE("distributed"),
        .TCQ(TCQ)
    ) read_data_skid_buffer_i_1 (
        .clk(clk),
        .rst_n(rst_n),
        .wdata({rdata_in_1, read_meta_in_1}),
        .wdata_valid(rdata_valid_in_1),
        .wdata_rd(rdata_rd_in_1),
        .rdata({rdata_1, read_meta_1}),
        .rdata_valid(rdata_valid_1),
        .rdata_rd(rdata_rd_1)
    );

    always @(posedge clk) begin
        if (~rst_n) begin
            running <= #TCQ 0;
        end
        else begin
            running <= #TCQ 1;
        end
    end

    assign rdata_valid_out = rdata_valid_0 || rdata_valid_1;

    always @(*) begin
        if (rdata_valid_0 && rdata_valid_1) begin
            rdata_rd_0 = rdata_rd_out;
            rdata_rd_1 = 0;
            rdata_out = rdata_0;
            read_meta_out = read_meta_0;
        end
        else if (rdata_valid_0) begin
            rdata_out = rdata_0;
            read_meta_out = read_meta_0;
            rdata_rd_0 = rdata_rd_out;
            rdata_rd_1 = 1;
        end
        else if (rdata_valid_1) begin
            rdata_out = rdata_1;
            read_meta_out = read_meta_1;
            rdata_rd_1 = rdata_rd_out;
            rdata_rd_0 = 1;
        end
        else begin
            rdata_out = 0;
            read_meta_out = 0;
            rdata_rd_1 = 1;
            rdata_rd_0 = 1;
        end
    end

endmodule
