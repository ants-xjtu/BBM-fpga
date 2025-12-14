`timescale 1ns / 1ps

module hybrid_buffer_interface_tb (
);
    
    parameter CELL_DATA_WIDTH = 8;
    parameter SRAM_ADDR_WIDTH = 8;
    parameter HBM_ADDR_WIDTH_PER_AXI_PORT = 23;
    parameter REQ_TYPE_WIDTH = 1;
    localparam REQ_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + REQ_TYPE_WIDTH;
    
    // clock and reset
    reg clk;
    reg rst_n;
    // sram write req
    reg sram_write_en_in;
    reg [SRAM_ADDR_WIDTH-1:0] sram_write_addr_in;
    reg [CELL_DATA_WIDTH-1:0] sram_write_data_in;
    wire sram_write_en_out;
    wire [SRAM_ADDR_WIDTH-1:0] sram_write_addr_out;
    wire [CELL_DATA_WIDTH-1:0] sram_write_data_out;
    // sram read req
    reg sram_read_en_in;
    reg [SRAM_ADDR_WIDTH-1:0] sram_read_addr_in;
    wire sram_read_en_out;
    wire [SRAM_ADDR_WIDTH-1:0] sram_read_addr_out;
    // sram read data
    reg [CELL_DATA_WIDTH-1:0] sram_read_data_in;
    reg sram_read_data_valid_in;
    wire [CELL_DATA_WIDTH-1:0] sram_read_data_out;
    wire sram_read_data_valid_out;
    // dram req
    reg dram_req_valid_in;
    reg [REQ_WIDTH-1:0] dram_req_in;
    wire dram_req_rd_in;
    wire dram_req_valid_out;
    wire [REQ_WIDTH-1:0] dram_req_out;
    reg dram_req_rd_out;
    // dram write data
    reg dram_write_data_valid_in;
    reg [CELL_DATA_WIDTH-1:0] dram_write_data_in;
    wire dram_write_data_rd_in;
    wire dram_write_data_valid_out;
    wire [CELL_DATA_WIDTH-1:0] dram_write_data_out;
    reg dram_write_data_rd_out;
    // dram read data
    reg [CELL_DATA_WIDTH-1:0] dram_read_data_in;
    reg dram_read_data_valid_in;
    wire [CELL_DATA_WIDTH-1:0] dram_read_data_out;
    wire dram_read_data_valid_out;
    // start signal
    wire running;

    hybrid_buffer_interface #(
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .SRAM_ADDR_WIDTH(SRAM_ADDR_WIDTH),
        .HBM_ADDR_WIDTH_PER_AXI_PORT(HBM_ADDR_WIDTH_PER_AXI_PORT),
        .REQ_TYPE_WIDTH(REQ_TYPE_WIDTH)
    ) UUT (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // sram write req
        .sram_write_en_in(sram_write_en_in),
        .sram_write_addr_in(sram_write_addr_in),
        .sram_write_data_in(sram_write_data_in),
        .sram_write_en_out(sram_write_en_out),
        .sram_write_addr_out(sram_write_addr_out),
        .sram_write_data_out(sram_write_data_out),
        // sram read req
        .sram_read_en_in(sram_read_en_in),
        .sram_read_addr_in(sram_read_addr_in),
        .sram_read_en_out(sram_read_en_out),
        .sram_read_addr_out(sram_read_addr_out),
        // sram read data
        .sram_read_data_in(sram_read_data_in),
        .sram_read_data_valid_in(sram_read_data_valid_in),
        .sram_read_data_out(sram_read_data_out),
        .sram_read_data_valid_out(sram_read_data_valid_out),
        // dram req
        .dram_req_valid_in(dram_req_valid_in),
        .dram_req_in(dram_req_in),
        .dram_req_rd_in(dram_req_rd_in),
        .dram_req_valid_out(dram_req_valid_out),
        .dram_req_out(dram_req_out),
        .dram_req_rd_out(dram_req_rd_out),
        // dram write data
        .dram_write_data_valid_in(dram_write_data_valid_in),
        .dram_write_data_in(dram_write_data_in),
        .dram_write_data_rd_in(dram_write_data_rd_in),
        .dram_write_data_valid_out(dram_write_data_valid_out),
        .dram_write_data_out(dram_write_data_out),
        .dram_write_data_rd_out(dram_write_data_rd_out),
        // dram read data
        .dram_read_data_in(dram_read_data_in),
        .dram_read_data_valid_in(dram_read_data_valid_in),
        .dram_read_data_out(dram_read_data_out),
        .dram_read_data_valid_out(dram_read_data_valid_out),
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
        rst_n = 0;

        sram_write_en_in = 0;
        sram_write_addr_in = 100;
        sram_write_data_in = 200;

        sram_read_en_in = 0;
        sram_read_addr_in = 150;

        sram_read_data_valid_in = 0;
        sram_read_data_in = 100;

        dram_req_valid_in = 0;
        dram_req_in = 10;
        dram_req_rd_out = 0;

        dram_write_data_valid_in = 0;
        dram_write_data_in = 300;
        dram_write_data_rd_out = 0;

        dram_read_data_in = 400;
        dram_read_data_valid_in = 0;

        #11;
        rst_n = 1;

        #10;
        fork
            // sram write req
            begin
                sram_write_en_in = 1;
                #10;
                sram_write_en_in = 0;
            end

            // sram read req
            begin
                #10;
                sram_read_en_in = 1;
                #10;
                sram_read_en_in = 0;
            end

            // sram read data
            begin
                #40;
                sram_read_data_valid_in = 1;
                #10;
                sram_read_data_valid_in = 0;
            end

            // dram req
            begin
                #20;
                dram_req_valid_in = 1;
                #10;
                dram_req_valid_in = 0;
                #10
                dram_req_rd_out = 1;
            end

            // dram write data
            begin
                #40;
                dram_write_data_valid_in = 1;
                dram_write_data_rd_out = 1;
                #10;
                dram_write_data_valid_in = 0;
            end

            // dram read data
            begin
                #100;
                dram_read_data_valid_in = 1;
                #10;
                dram_read_data_valid_in = 0;
            end
        join
    end

endmodule