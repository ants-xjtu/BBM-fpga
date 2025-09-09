`timescale 1ns / 1ps

module sram_data_distribution_tb (
    
);
    
    parameter CELL_DATA_WIDTH = 4096;
    parameter PORT_WIDTH = 4;
    parameter PREFETCH_ADDR_WIDTH = 10;
    parameter CELL_ID_WIDTH = 64;
    parameter SRAM_READ_META_WIDTH = PREFETCH_ADDR_WIDTH + CELL_ID_WIDTH;

    // clock and reset
    reg clk;
    reg rst_n;
    // sram read data in
    wire sram_read_rd;
    reg sram_read_to_dram_in;
    reg sram_read_to_tx_in;
    reg [CELL_DATA_WIDTH-1:0] sram_read_data_in;
    reg [PORT_WIDTH-1:0] sram_read_port_in;
    reg [SRAM_READ_META_WIDTH-1:0] sram_read_meta_in;
    // sram read data out
    wire [CELL_DATA_WIDTH-1:0] sram_read_data_out;
    wire [PORT_WIDTH-1:0] sram_read_port_out;
    wire [SRAM_READ_META_WIDTH-1:0] sram_read_meta_out;
    wire sram_read_to_dram_out;
    wire sram_read_to_tx_out;
    reg sram_read_to_dram_rd_out;
    reg sram_read_to_tx_rd_out;
    // start signal
    wire running;

    sram_data_distribution #(
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .PORT_WIDTH(PORT_WIDTH),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .CELL_ID_WIDTH(CELL_ID_WIDTH)
    ) UUT (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // sram read data in
        .sram_read_rd(sram_read_rd),
        .sram_read_to_dram_in(sram_read_to_dram_in),
        .sram_read_to_tx_in(sram_read_to_tx_in),
        .sram_read_data_in(sram_read_data_in),
        .sram_read_port_in(sram_read_port_in),
        .sram_read_meta_in(sram_read_meta_in),
        // sram read data out
        .sram_read_data_out(sram_read_data_out),
        .sram_read_port_out(sram_read_port_out),
        .sram_read_meta_out(sram_read_meta_out),
        .sram_read_to_dram_out(sram_read_to_dram_out),
        .sram_read_to_tx_out(sram_read_to_tx_out),
        .sram_read_to_dram_rd_out(sram_read_to_dram_rd_out),
        .sram_read_to_tx_rd_out(sram_read_to_tx_rd_out),
        // start signal
        .running(running)
    );

    always begin
        clk = 1;
        #5;
        clk = 0;
        #5;
    end

    initial begin
        $dumpfile("sram_data_distribution_tb.vcd");
        $dumpvars(0, sram_data_distribution_tb);
    end

    initial begin
        rst_n = 0;
        sram_read_to_dram_rd_out = 1;
        sram_read_to_tx_rd_out = 1;
        sram_read_to_dram_in = 0;
        sram_read_to_tx_in = 0;
        sram_read_data_in = {CELL_DATA_WIDTH/2{2'b01}};
        sram_read_meta_in = 100;

        #11
        rst_n = 1;

        #10
        fork
            begin
                repeat (3) begin
                    sram_read_to_tx_in = 1;
                    sram_read_port_in = 0;
                    sram_read_meta_in += 100;
                    #10;
                end
                sram_read_to_tx_in = 0;

                #20;
                repeat (9) begin
                    sram_read_to_dram_in = 1;
                    sram_read_port_in = 1;
                    sram_read_meta_in += 100;
                    #10;
                end
                sram_read_to_dram_in = 0;
                sram_read_to_tx_in = 1;
                sram_read_port_in = 2;
                sram_read_meta_in += 100;
                #10;
                repeat (2) begin
                    sram_read_to_tx_in = 1;
                    sram_read_port_in = 2;
                    sram_read_meta_in += 100;
                    #40;
                end
                sram_read_to_tx_in = 0;
                sram_read_to_dram_in = 1;
                sram_read_port_in = 3;
                sram_read_meta_in += 100;
                #40;
                repeat (8) begin
                    sram_read_to_dram_in = 1;
                    sram_read_port_in = 3;
                    sram_read_meta_in += 100;
                    #20;
                end
                sram_read_to_dram_in = 0;
            end

            // rd
            begin
                #40;
                sram_read_to_tx_rd_out = 0;
                #140;
                sram_read_to_tx_rd_out = 1;
                #10
                sram_read_to_tx_rd_out = 0;
                #30;

                repeat (2) begin
                    sram_read_to_tx_rd_out = 1;
                    #10;
                    sram_read_to_tx_rd_out = 0;
                    #30;
                end
                sram_read_to_tx_rd_out = 1;
            end

            begin
                #150;
                sram_read_to_dram_rd_out = 0;
                #130;

                repeat(9) begin
                    sram_read_to_dram_rd_out = 1;
                    #10;
                    sram_read_to_dram_rd_out = 0;
                    #10;
                end
                sram_read_to_dram_rd_out = 1;
            end
        join
    end

endmodule