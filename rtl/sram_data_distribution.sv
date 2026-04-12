`timescale 1ns / 1ps

module sram_data_distribution #(
    parameter CELL_DATA_WIDTH = 4096,
    parameter PORT_WIDTH = 3,
    parameter PREFETCH_ADDR_WIDTH = 9,
    parameter READ_DATA_FIFO_DEPTH = 64,
    localparam SRAM_READ_META_WIDTH = PREFETCH_ADDR_WIDTH,
    parameter TCQ = 1
) (
    // clock and reset
    input clk,
    input rst_n,
    // sram read meta in
    input sram_read_to_dram_in,
    input sram_read_to_tx_in,
    input [PORT_WIDTH-1:0] sram_read_port_in,
    input [SRAM_READ_META_WIDTH-1:0] sram_read_meta_in,
    // sram read data in
    input [CELL_DATA_WIDTH-1:0] sram_read_data_in,
    input sram_read_data_valid_in,
    // sram read data out
    output [CELL_DATA_WIDTH-1:0] sram_read_data_out,
    output [PORT_WIDTH-1:0] sram_read_port_out,
    output [SRAM_READ_META_WIDTH-1:0] sram_read_meta_out,
    output sram_read_to_dram_out, // need reset
    output sram_read_to_tx_out, // need reset
    // start signal
    output reg running
);

    reg [SRAM_READ_META_WIDTH-1:0] sram_read_meta_reg;
    reg [PORT_WIDTH-1:0] sram_read_port_reg;
    reg sram_read_to_tx_reg;
    reg sram_read_to_dram_reg;
    reg [CELL_DATA_WIDTH-1:0] sram_read_data_reg;
    reg sram_read_data_valid_reg;
    reg sram_read_meta_valid_reg;
    
    wire data_valid;
    wire data_rd;

    assign data_valid = sram_read_meta_valid_reg & sram_read_data_valid_reg;
    assign data_rd = data_valid;

    wire sram_read_meta_valid;
    wire [SRAM_READ_META_WIDTH-1:0] sram_read_meta;
    wire [PORT_WIDTH-1:0] sram_read_port;
    wire sram_read_to_tx;
    wire sram_read_to_dram;
    reg sram_read_meta_rd;

    wire sram_read_data_valid;
    wire [CELL_DATA_WIDTH-1:0] sram_read_data;
    reg sram_read_data_rd;

    // output
    assign sram_read_meta_out = sram_read_meta_reg;
    assign sram_read_to_tx_out = data_valid & sram_read_to_tx_reg;
    assign sram_read_to_dram_out = data_valid & sram_read_to_dram_reg;
    assign sram_read_port_out = sram_read_port_reg;
    assign sram_read_data_out = sram_read_data_reg;

    always @(posedge clk) begin
        if (~rst_n) begin
            running <= 0;
        end
        else begin
            running <= 1;
        end
    end

    always @(*) begin
        if (~sram_read_data_valid_reg) begin
            sram_read_data_rd = 1;
        end
        else begin
            sram_read_data_rd = data_rd;
        end

        if (~sram_read_meta_valid_reg) begin
            sram_read_meta_rd = 1;
        end
        else begin
            sram_read_meta_rd = data_rd;
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            sram_read_meta_valid_reg <= #TCQ 0;
            sram_read_data_valid_reg <= #TCQ 0;
        end
        else begin
            if (sram_read_data_rd) begin
                if (sram_read_data_valid) begin
                    sram_read_data_valid_reg <= #TCQ 1;
                    sram_read_data_reg <= #TCQ sram_read_data;
                end
                else begin
                    sram_read_data_valid_reg <= #TCQ 0;
                end
            end

            if (sram_read_meta_rd) begin
                if (sram_read_meta_valid) begin
                    sram_read_meta_valid_reg <= #TCQ 1;
                    sram_read_meta_reg <= #TCQ sram_read_meta;
                    sram_read_port_reg <= #TCQ sram_read_port;
                    sram_read_to_tx_reg <= #TCQ sram_read_to_tx;
                    sram_read_to_dram_reg <= #TCQ sram_read_to_dram;
                end
                else begin
                    sram_read_meta_valid_reg <= #TCQ 0;
                end
            end
        end
    end

    fwft_fifo #(
        .DATA_WIDTH(SRAM_READ_META_WIDTH + PORT_WIDTH + 2),
        .DEPTH(READ_DATA_FIFO_DEPTH),
        .TCQ(TCQ)
    ) sram_read_meta_fifo_i (
        .clk(clk),
        .rst_n(rst_n),
        .wdata({sram_read_meta_in, sram_read_port_in, sram_read_to_tx_in, sram_read_to_dram_in}),
        .wdata_valid(sram_read_to_dram_in | sram_read_to_tx_in),
        .wdata_rd(),
        .rdata({sram_read_meta, sram_read_port, sram_read_to_tx, sram_read_to_dram}),
        .rdata_valid(sram_read_meta_valid),
        .rdata_rd(sram_read_meta_rd)
    );

    fwft_fifo #(
        .DATA_WIDTH(CELL_DATA_WIDTH),
        .DEPTH(READ_DATA_FIFO_DEPTH),
        .TCQ(TCQ)
    ) sram_read_data_fifo_i (
        .clk(clk),
        .rst_n(rst_n),
        .wdata(sram_read_data_in),
        .wdata_valid(sram_read_data_valid_in),
        .wdata_rd(),
        .rdata(sram_read_data),
        .rdata_valid(sram_read_data_valid),
        .rdata_rd(sram_read_data_rd)
    );

endmodule
