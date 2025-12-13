`timescale 1ns / 1ps

module sram_manager #(
    parameter SRAM_ADDR_WIDTH = 12,
    parameter CELL_DATA_WIDTH = 4096,
    parameter TCQ = 1
) (
    // clock and reset
    input clk,
    input rst_n,
    // sram write req
    input sram_write_en,
    input [CELL_DATA_WIDTH-1:0] sram_write_data,
    input [SRAM_ADDR_WIDTH-1:0] sram_write_addr,
    // sram read req
    input sram_read_en,
    input [SRAM_ADDR_WIDTH-1:0] sram_read_addr,
    // sram read data
    output [CELL_DATA_WIDTH-1:0] sram_read_data,
    output sram_read_data_valid
);
    
    reg sram_write_en_reg;
    reg [SRAM_ADDR_WIDTH-1:0] sram_write_addr_reg;
    reg [CELL_DATA_WIDTH-1:0] sram_write_data_reg;

    reg sram_read_en_reg;
    reg [SRAM_ADDR_WIDTH-1:0] sram_read_addr_reg;

    reg sram_read_data_valid_r1;
    reg sram_read_data_valid_r2;
    wire [CELL_DATA_WIDTH-1:0] sram_read_data_r1;
    reg [CELL_DATA_WIDTH-1:0] sram_read_data_r2;

    assign sram_read_data_valid = sram_read_data_valid_r2;
    assign sram_read_data = sram_read_data_r2;

    // control signal
    always @(posedge clk) begin
        if (~rst_n) begin
            sram_write_en_reg <= #TCQ 0;
            sram_read_en_reg <= #TCQ 0;
        end
        else begin
            // write req
            if (sram_write_en) begin
                sram_write_en_reg <= #TCQ 1;
                sram_write_addr_reg <= #TCQ sram_write_addr;
                sram_write_data_reg <= #TCQ sram_write_data;
            end
            else begin
                sram_write_en_reg <= #TCQ 0;
            end

            // read req
            if (sram_read_en) begin
                sram_read_en_reg <= #TCQ 1;
                sram_read_addr_reg <= #TCQ sram_read_addr;
            end
            else begin
                sram_read_en_reg <= #TCQ 0;
            end
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            sram_read_data_valid_r1 <= #TCQ 0;
            sram_read_data_valid_r2 <= #TCQ 0;
        end
        else begin
            sram_read_data_valid_r1 <= #TCQ sram_read_en_reg;
            sram_read_data_valid_r2 <= #TCQ sram_read_data_valid_r1;

            sram_read_data_r2 <= #TCQ sram_read_data_r1;
        end
    end
 
    global_cell_mem global_cell_mem_i (
        // read port A
        .addra(sram_read_addr_reg),
        .clka(clk),
        .douta(sram_read_data_r1),
        .ena(sram_read_en_reg),
        .wea(1'b0),
        // write port B
        .addrb(sram_write_addr_reg),
        .clkb(clk),
        .dinb(sram_write_data_reg),
        .enb(sram_write_en_reg),
        .web(sram_write_en_reg)
    );

endmodule