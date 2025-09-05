`timescale 1ns / 1ps

module sram_data_distribution #(
    parameter CELL_DATA_WIDTH = 4096,
    parameter PORT_WIDTH = 4,
    parameter PREFETCH_ADDR_WIDTH = 10,
    parameter CELL_ID_WIDTH = 64,
    localparam READ_META_WIDTH = PREFETCH_ADDR_WIDTH + CELL_ID_WIDTH,
    parameter TCQ = 1
) (
    // clock and reset
    input clk,
    input rst_n,
    // sram read data in
    output sram_read_rd,
    input sram_read_to_dram_in,
    input sram_read_to_tx_in,
    input [CELL_DATA_WIDTH-1:0] sram_read_data_in,
    input [PORT_WIDTH-1:0] sram_read_port_in,
    input [READ_META_WIDTH-1:0] sram_read_meta_in,
    // sram read data out
    output reg [CELL_DATA_WIDTH-1:0] sram_read_data_out,
    output reg [CELL_DATA_WIDTH-1:0] sram_read_port_out,
    output reg [READ_META_WIDTH-1:0] sram_read_meta_out,
    output reg sram_read_to_dram_out,
    output reg sram_read_to_tx_out,
    input sram_read_to_dram_rd_out,
    input sram_read_to_tx_rd_out,
    // start signal
    output reg running
);

    always @(posedge clk) begin
        if (~rst_n) begin
            sram_read_to_dram_out <= #TCQ 0;
            sram_read_to_tx_out <= #TCQ 0;
            running <= #TCQ 0;
        end
        else begin
            running <= #TCQ 1;
            sram_read_data_out <= #TCQ sram_read_data_in;
            sram_read_port_out <= #TCQ sram_read_port_in;
            sram_read_meta_out <= #TCQ sram_read_meta_in;

            if (sram_read_to_tx_rd_out) begin
                if (sram_read_to_tx_in) begin
                    sram_read_to_tx_out <= #TCQ 1;
                end
                else begin
                    sram_read_to_tx_out <= #TCQ 0;
                end
            end

            if (sram_read_to_dram_rd_out) begin
                if (sram_read_to_dram_in) begin
                    sram_read_to_dram_out <= #TCQ 1;
                end
                else begin
                    sram_read_to_dram_out <= #TCQ 0;
                end
            end
        end
    end

endmodule