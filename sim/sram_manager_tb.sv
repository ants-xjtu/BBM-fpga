`timescale 1ns / 1ps

module sram_manager_tb (
);
    
    parameter SRAM_ADDR_WIDTH = 8;
    parameter CELL_DATA_WIDTH = 8;

    // clock and reset
    reg clk;
    reg rst_n;
    // sram write req
    reg sram_write_en;
    reg [CELL_DATA_WIDTH-1:0] sram_write_data;
    reg [SRAM_ADDR_WIDTH-1:0] sram_write_addr;
    // sram read req
    reg sram_read_en;
    reg [SRAM_ADDR_WIDTH-1:0] sram_read_addr;
    wire [CELL_DATA_WIDTH-1:0] sram_read_data;
    wire sram_read_data_valid;
    // start
    wire running;

    sram_manager #(
        .SRAM_ADDR_WIDTH(SRAM_ADDR_WIDTH),
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH)
    ) UUT (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // sram write req
        .sram_write_en(sram_write_en),
        .sram_write_data(sram_write_data),
        .sram_write_addr(sram_write_addr),
        // sram read req
        .sram_read_en(sram_read_en),
        .sram_read_addr(sram_read_addr),
        // sram read data
        .sram_read_data(sram_read_data),
        .sram_read_data_valid(sram_read_data_valid),
        // start
        .running(running)
    );

    always begin
        clk = 1;
        #5;
        clk = 0;
        #5;
    end

    initial begin
        rst_n = 0;
        sram_read_addr = 0;
        sram_write_addr = 0;
        sram_write_data = 100;
        sram_write_en = 0;
        sram_read_en = 0;

        #11;
        rst_n = 1;

        fork    
            begin
                #10;
                sram_write_en = 1;
                repeat (100) begin
                    sram_write_addr += 1;
                    sram_write_data += 1;
                    #10;
                end
            end    
            
            begin
                #20;
                sram_read_en = 1;
                repeat (100) begin
                    sram_read_addr += 1;
                    #10;
                end
            end
        join
    end

endmodule