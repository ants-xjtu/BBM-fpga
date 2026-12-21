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
    output sram_read_data_valid,
    // start signal
    output reg running
);
    
    localparam BRAM_ADDR_WIDTH = 12;
    localparam BRAM_DATA_WIDTH = 4096;

    wire [BRAM_ADDR_WIDTH-1:0] b_w_addr;
    wire [BRAM_DATA_WIDTH-1:0] b_w_data;
    wire [BRAM_ADDR_WIDTH-1:0] b_r_addr;
    wire [BRAM_DATA_WIDTH-1:0] b_r_data;

    reg sram_write_en_reg;
    reg [SRAM_ADDR_WIDTH-1:0] sram_write_addr_reg;
    reg [CELL_DATA_WIDTH-1:0] sram_write_data_reg;

    reg sram_read_en_reg;
    reg [SRAM_ADDR_WIDTH-1:0] sram_read_addr_reg;

    reg sram_read_data_valid_r1;
    reg sram_read_data_valid_r2;
    // Keep the payload RAM when the traffic sink only observes transmit events.
    (* DONT_TOUCH = "TRUE" *)
    reg [CELL_DATA_WIDTH-1:0] sram_read_data_reg;

    assign b_w_data = sram_write_data_reg;
    assign b_w_addr = sram_write_addr_reg;
    assign b_r_addr = sram_read_addr_reg;

    assign sram_read_data_valid = sram_read_data_valid_r2;
    assign sram_read_data = sram_read_data_reg;

    always @(posedge clk) begin
        if (~rst_n) begin
            running <= 0;
        end
        else begin
            running <= 1;
        end
    end

    // Reset the transaction flags separately from the wide payload registers.
    always @(posedge clk) begin
        if (sram_write_en) begin
            sram_write_data_reg <= #TCQ sram_write_data;
        end
        sram_read_data_reg <= #TCQ b_r_data;
    end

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
        end
    end
 
    global_cell_mem global_cell_mem_i (
        // read port A
        .addra(b_r_addr),
        .clka(clk),
        .douta(b_r_data),
        .ena(sram_read_en_reg),
        .wea(1'b0),
        // write port B
        .addrb(b_w_addr),
        .clkb(clk),
        .dinb(b_w_data),
        .enb(sram_write_en_reg),
        .web(sram_write_en_reg)
    );

endmodule