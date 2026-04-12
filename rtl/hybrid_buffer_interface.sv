`timescale 1ns / 1ps

module hybrid_buffer_interface #(
    parameter CELL_DATA_WIDTH = 4096,
    parameter SRAM_ADDR_WIDTH = 12,
    parameter DRAM_BUCKET_ADDR_WIDTH = 14,
    parameter PACKED_CELL_NUM = 16,
    localparam REQ_WIDTH = DRAM_BUCKET_ADDR_WIDTH + 1,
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
    input [CELL_DATA_WIDTH*PACKED_CELL_NUM-1:0] dram_write_data_in,
    output dram_write_data_rd_in,
    output dram_write_data_valid_out,
    output [CELL_DATA_WIDTH*PACKED_CELL_NUM-1:0] dram_write_data_out,
    input dram_write_data_rd_out,
    // dram read data
    input [CELL_DATA_WIDTH*PACKED_CELL_NUM-1:0] dram_read_data_in,
    input dram_read_data_valid_in,
    output dram_read_data_rd_in,
    output [CELL_DATA_WIDTH*PACKED_CELL_NUM-1:0] dram_read_data_out,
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

    reg dram_req_valid_reg;
    reg [REQ_WIDTH-1:0] dram_req_reg;

    reg dram_write_data_valid_reg;
    reg [CELL_DATA_WIDTH*PACKED_CELL_NUM-1:0] dram_write_data_reg;

    reg dram_read_data_valid_reg;
    reg [CELL_DATA_WIDTH*PACKED_CELL_NUM-1:0] dram_read_data_reg;

    // output
    assign sram_write_en_out = sram_write_en_reg;
    assign sram_write_addr_out = sram_write_addr_reg;
    assign sram_write_data_out = sram_write_data_reg;

    assign sram_read_en_out = sram_read_en_reg;
    assign sram_read_addr_out = sram_read_addr_reg;

    assign sram_read_data_valid_out = sram_read_data_valid_reg;
    assign sram_read_data_out = sram_read_data_reg;

    assign dram_req_valid_out = dram_req_valid_reg;
    assign dram_req_out = dram_req_reg;
    assign dram_req_rd_in = (dram_req_valid_reg) ?  dram_req_rd_out : 1'b1;

    assign dram_write_data_out = dram_write_data_reg;
    assign dram_write_data_valid_out = dram_write_data_valid_reg;
    assign dram_write_data_rd_in = (dram_write_data_valid_reg) ? dram_write_data_rd_out : 1'b1;

    assign dram_read_data_valid_out = dram_read_data_valid_reg;
    assign dram_read_data_out = dram_read_data_reg;
    assign dram_read_data_rd_in = (dram_read_data_valid_reg) ? dram_read_data_rd_out : 1'b1;

    always @(posedge clk) begin
        if (~rst_n) begin
            running <= #TCQ 0;
        end
        else begin
            running <= #TCQ 1;
        end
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
                sram_write_data_reg <= #TCQ sram_write_data_in;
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
            if (sram_read_data_valid_in) begin
                sram_read_data_valid_reg <= #TCQ 1;
                sram_read_data_reg <= #TCQ sram_read_data_in;
            end
            else begin
                sram_read_data_valid_reg <= #TCQ 0;
            end
        end
    end
    
    always @(posedge clk) begin
        if (~rst_n) begin
            dram_req_valid_reg <= #TCQ 0;
        end
        else begin
            if (dram_req_rd_in) begin
                if (dram_req_valid_in) begin
                    dram_req_valid_reg <= #TCQ 1;
                    dram_req_reg <= #TCQ dram_req_in;
                end
                else begin
                    dram_req_valid_reg <= #TCQ 0;
                end
            end
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            dram_write_data_valid_reg <= #TCQ 0;
        end
        else begin
            if (dram_write_data_rd_in) begin
                if (dram_write_data_valid_in) begin
                    dram_write_data_valid_reg <= #TCQ 1;
                    dram_write_data_reg <= #TCQ dram_write_data_in;
                end
                else begin
                    dram_write_data_valid_reg <= #TCQ 0;
                end
            end
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            dram_read_data_valid_reg <= #TCQ 0;
        end
        else begin
            if (dram_read_data_rd_in) begin
                if (dram_read_data_valid_in) begin
                    dram_read_data_valid_reg <= #TCQ 1;
                    dram_read_data_reg <= #TCQ dram_read_data_in;
                end
                else begin
                    dram_read_data_valid_reg <= #TCQ 0;
                end
            end
        end
    end

endmodule