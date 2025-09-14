`timescale 1ns / 1ps

module sram_data_distribution #(
    parameter CELL_DATA_WIDTH = 4096,
    parameter PORT_WIDTH = 4,
    parameter PREFETCH_ADDR_WIDTH = 10,
    parameter CELL_ID_WIDTH = 64,
    localparam SRAM_READ_META_WIDTH = PREFETCH_ADDR_WIDTH + CELL_ID_WIDTH,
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
    input [SRAM_READ_META_WIDTH-1:0] sram_read_meta_in,
    // sram read data out
    output reg [CELL_DATA_WIDTH-1:0] sram_read_data_out = 0,
    output reg [PORT_WIDTH-1:0] sram_read_port_out = 0,
    output reg [SRAM_READ_META_WIDTH-1:0] sram_read_meta_out = 0,
    output reg sram_read_to_dram_out, // need reset
    output reg sram_read_to_tx_out, // need reset
    input sram_read_to_dram_rd_out,
    input sram_read_to_tx_rd_out,
    // start signal
    output reg running
);

    assign sram_read_rd = (sram_read_to_tx_out) ? sram_read_to_tx_rd_out : ((sram_read_to_dram_out) ? sram_read_to_dram_rd_out : 1'b1);

    always @(posedge clk) begin
        if (~rst_n) begin
            sram_read_to_dram_out <= #TCQ 0;
            sram_read_to_tx_out <= #TCQ 0;
            running <= #TCQ 0;
        end
        else begin
            running <= #TCQ 1;
            if (sram_read_rd) begin
                if (sram_read_to_tx_in) begin
                    sram_read_to_tx_out <= #TCQ 1;
                    sram_read_to_dram_out <= #TCQ 0;
                    sram_read_data_out <= #TCQ sram_read_data_in;
                    sram_read_port_out <= #TCQ sram_read_port_in;
                    sram_read_meta_out <= #TCQ sram_read_meta_in;
                end
                else if (sram_read_to_dram_in) begin
                    sram_read_to_tx_out <= #TCQ 0;
                    sram_read_to_dram_out <= #TCQ 1;
                    sram_read_data_out <= #TCQ sram_read_data_in;
                    sram_read_port_out <= #TCQ sram_read_port_in;
                    sram_read_meta_out <= #TCQ sram_read_meta_in;
                end
                else begin
                    sram_read_to_tx_out <= #TCQ 0;
                    sram_read_to_dram_out <= #TCQ 0;
                    sram_read_data_out <= #TCQ 0;
                    sram_read_port_out <= #TCQ 0;
                    sram_read_meta_out <= #TCQ 0;
                end
            end
        end
    end

endmodule