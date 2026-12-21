`timescale 1ns / 1ps

module hybrid_buffer_interface #(
    parameter CELL_DATA_WIDTH = 4096,
    parameter HBM_ADDR_WIDTH_PER_AXI_PORT = 23,
    parameter SRAM_ADDR_WIDTH = 12,
    parameter DRAM_BUCKET_ADDR_WIDTH = 14,
    localparam REQ_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + 1,
    parameter TCQ = 1
) (
    // clock and reset
    input clk,
    input rst_n,
    // sram write req
    input sram_write_en_in,
    input [SRAM_ADDR_WIDTH-1:0] sram_write_addr_in,
    input [CELL_DATA_WIDTH-1:0] sram_write_data_in,
    output sram_write_en_out,
    output [SRAM_ADDR_WIDTH-1:0] sram_write_addr_out,
    output [CELL_DATA_WIDTH-1:0] sram_write_data_out,
    // sram read req
    input sram_read_en_in,
    input [SRAM_ADDR_WIDTH-1:0] sram_read_addr_in,
    output sram_read_en_out,
    output [SRAM_ADDR_WIDTH-1:0] sram_read_addr_out,
    // sram read data
    input [CELL_DATA_WIDTH-1:0] sram_read_data_in,
    input sram_read_data_valid_in,
    output [CELL_DATA_WIDTH-1:0] sram_read_data_out,
    output sram_read_data_valid_out,
    // dram req
    input dram_req_valid_in,
    input [REQ_WIDTH-1:0] dram_req_in,
    output dram_req_rd_in,
    output dram_req_valid_out,
    output [REQ_WIDTH-1:0] dram_req_out,
    input dram_req_rd_out,
    // dram write data
    input dram_write_data_valid_in,
    input [CELL_DATA_WIDTH-1:0] dram_write_data_in,
    output dram_write_data_rd_in,
    output dram_write_data_valid_out,
    output [CELL_DATA_WIDTH-1:0] dram_write_data_out,
    input dram_write_data_rd_out,
    // dram read data
    input [CELL_DATA_WIDTH-1:0] dram_read_data_in,
    input dram_read_data_valid_in,
    output dram_read_data_rd_in,
    output [CELL_DATA_WIDTH-1:0] dram_read_data_out,
    output dram_read_data_valid_out,
    input dram_read_data_rd_out,
    // start signal
    output reg running
);

    reg sram_write_en_reg;
    reg [SRAM_ADDR_WIDTH-1:0] sram_write_addr_reg;
    reg [CELL_DATA_WIDTH-1:0] sram_write_data_reg;

    reg sram_read_en_reg;
    reg [SRAM_ADDR_WIDTH-1:0] sram_read_addr_reg;

    reg sram_read_data_valid_reg;
    reg [CELL_DATA_WIDTH-1:0] sram_read_data_reg;

    // output
    assign sram_write_en_out = sram_write_en_reg;
    assign sram_write_addr_out = sram_write_addr_reg;
    assign sram_write_data_out = sram_write_data_reg;

    assign sram_read_en_out = sram_read_en_reg;
    assign sram_read_addr_out = sram_read_addr_reg;

    assign sram_read_data_valid_out = sram_read_data_valid_reg;
    assign sram_read_data_out = sram_read_data_reg;

    fwft_fifo #(
        .DATA_WIDTH(REQ_WIDTH),
        .DEPTH(2),
        .TYPE("distributed"),
        .TCQ(TCQ)
    ) dram_req_skid_buffer_i (
        .clk(clk),
        .rst_n(rst_n),
        .wdata(dram_req_in),
        .wdata_valid(dram_req_valid_in),
        .wdata_rd(dram_req_rd_in),
        .rdata(dram_req_out),
        .rdata_valid(dram_req_valid_out),
        .rdata_rd(dram_req_rd_out)
    );

    fwft_fifo #(
        .DATA_WIDTH(CELL_DATA_WIDTH),
        .DEPTH(2),
        .TYPE("distributed"),
        .TCQ(TCQ)
    ) dram_write_data_skid_buffer_i (
        .clk(clk),
        .rst_n(rst_n),
        .wdata(dram_write_data_in),
        .wdata_valid(dram_write_data_valid_in),
        .wdata_rd(dram_write_data_rd_in),
        .rdata(dram_write_data_out),
        .rdata_valid(dram_write_data_valid_out),
        .rdata_rd(dram_write_data_rd_out)
    );

    fwft_fifo #(
        .DATA_WIDTH(CELL_DATA_WIDTH),
        .DEPTH(2),
        .TYPE("distributed"),
        .TCQ(TCQ)
    ) dram_read_data_skid_buffer_i (
        .clk(clk),
        .rst_n(rst_n),
        .wdata(dram_read_data_in),
        .wdata_valid(dram_read_data_valid_in),
        .wdata_rd(dram_read_data_rd_in),
        .rdata(dram_read_data_out),
        .rdata_valid(dram_read_data_valid_out),
        .rdata_rd(dram_read_data_rd_out)
    );

    always @(posedge clk) begin
        if (~rst_n) begin
            running <= #TCQ 0;
        end
        else begin
            running <= #TCQ 1;
        end
    end

    // SRAM reads have no backpressure.
    always @(posedge clk) begin
        if (sram_write_en_in) begin
            sram_write_data_reg <= #TCQ sram_write_data_in;
        end
        sram_read_data_reg <= #TCQ sram_read_data_in;
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            sram_write_en_reg <= #TCQ 0;
            sram_read_en_reg <= #TCQ 0;
        end
        else begin
            // write req
            if (sram_write_en_in) begin
                sram_write_en_reg <= #TCQ 1;
                sram_write_addr_reg <= #TCQ sram_write_addr_in;
            end
            else begin
                sram_write_en_reg <= #TCQ 0;
            end

            // read req
            if (sram_read_en_in) begin
                sram_read_en_reg <= #TCQ 1;
                sram_read_addr_reg <= #TCQ sram_read_addr_in;
            end
            else begin
                sram_read_en_reg <= #TCQ 0;
            end
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            sram_read_data_valid_reg <= #TCQ 0;
        end
        else begin
            sram_read_data_valid_reg <= #TCQ sram_read_data_valid_in;
        end
    end
    
endmodule
