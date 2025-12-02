`timescale 1ns / 1ps

module prefetch_buffer_enqueue_tb (

);

    parameter CELL_DATA_WIDTH = 8;
    parameter PREFETCH_ADDR_WIDTH = 8;
    parameter CELL_ID_WIDTH = 8;
    parameter READ_DATA_FIFO_DEPTH = 8;
    localparam SRAM_READ_META_WIDTH = PREFETCH_ADDR_WIDTH + CELL_ID_WIDTH;

    // clock and reset
    reg clk;
    reg rst_n;
    // cell from sram
    reg [CELL_DATA_WIDTH-1:0] sram_read_data_in;
    wire [SRAM_READ_META_WIDTH-1:0] sram_read_meta_in;
    reg sram_read_to_tx_in;
    wire sram_read_to_tx_rd_in;
    // cell from dram
    reg [CELL_DATA_WIDTH-1:0] dram_read_data_in;
    wire [SRAM_READ_META_WIDTH-1:0] dram_read_meta_in;
    reg dram_read_to_tx_in;
    wire dram_read_to_tx_rd_in;
    // cell out
    wire [CELL_DATA_WIDTH-1:0] read_data_out;
    wire [SRAM_READ_META_WIDTH-1:0] read_meta_out;
    wire read_to_tx_out;
    reg read_to_tx_rd_out;
    // credit
    wire increase_cell_tx_fifo_credit;
    // start signal
    wire running;
    
    reg [CELL_ID_WIDTH-1:0] sram_read_meta_cell_id;
    reg [PREFETCH_ADDR_WIDTH-1:0] sram_read_meta_prefetch_addr;

    assign sram_read_meta_in = {sram_read_meta_prefetch_addr, sram_read_meta_cell_id};

    reg [CELL_ID_WIDTH-1:0] dram_read_meta_cell_id;
    reg [PREFETCH_ADDR_WIDTH-1:0] dram_read_meta_prefetch_addr;

    assign dram_read_meta_in = {dram_read_meta_prefetch_addr, dram_read_meta_cell_id};

    prefetch_buffer_enqueue #(
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .CELL_ID_WIDTH(CELL_ID_WIDTH),
        .READ_DATA_FIFO_DEPTH(READ_DATA_FIFO_DEPTH)
    ) UUT (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // cell from sram
        .sram_read_data_in(sram_read_data_in),
        .sram_read_meta_in(sram_read_meta_in),
        .sram_read_to_tx_in(sram_read_to_tx_in),
        .sram_read_to_tx_rd_in(sram_read_to_tx_rd_in),
        // cell from dram
        .dram_read_data_in(dram_read_data_in),
        .dram_read_meta_in(dram_read_meta_in),
        .dram_read_to_tx_in(dram_read_to_tx_in),
        .dram_read_to_tx_rd_in(dram_read_to_tx_rd_in),
        // cell out
        .read_data_out(read_data_out),
        .read_meta_out(read_meta_out),
        .read_to_tx_out(read_to_tx_out),
        .read_to_tx_rd_out(read_to_tx_rd_out),
        // credit
        .increase_cell_tx_fifo_credit(increase_cell_tx_fifo_credit),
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
        $dumpfile("prefetch_buffer_enqueue_tb.vcd");
        $dumpvars(0, prefetch_buffer_enqueue_tb);
    end

    initial begin
        rst_n = 0;
        sram_read_to_tx_in = 0;
        dram_read_to_tx_in = 0;
        read_to_tx_rd_out = 1;
        sram_read_data_in = {CELL_DATA_WIDTH/2{2'b01}};
        dram_read_data_in = {CELL_DATA_WIDTH/2{2'b10}};

        #11
        rst_n = 1;

        #20;
        fork
            // sram read data
            begin
                sram_read_meta_prefetch_addr = 0;
                sram_read_meta_cell_id = 0;
                repeat (6) begin
                    sram_read_to_tx_in = 1;
                    sram_read_data_in += 1;
                    sram_read_meta_cell_id += 1;
                    sram_read_meta_prefetch_addr += 1;
                    #10;
                end
                sram_read_to_tx_in = 0;

                #150;

                sram_read_meta_prefetch_addr = 12;
                sram_read_meta_cell_id = 12;
                repeat (12) begin
                    sram_read_data_in += 1;
                    sram_read_to_tx_in = 1;
                    sram_read_meta_cell_id += 1;
                    sram_read_meta_prefetch_addr += 1;
                    #10;
                end
                sram_read_to_tx_in = 0;
            end

            // dram read data
            begin
                #240;
                
                dram_read_meta_prefetch_addr = 6;
                dram_read_meta_cell_id = 6;
                repeat (6) begin
                    dram_read_data_in += 1;
                    dram_read_to_tx_in = 1;
                    dram_read_meta_prefetch_addr += 1;
                    dram_read_meta_cell_id += 1;
                    #10;
                end

                dram_read_meta_prefetch_addr = 24;
                dram_read_meta_cell_id = 24;
                repeat (12) begin
                    dram_read_data_in += 1;
                    dram_read_to_tx_in = 1;
                    dram_read_meta_prefetch_addr += 1;
                    dram_read_meta_cell_id += 1;
                    #10;
                end
                dram_read_to_tx_in = 0;

            end
        join
    end

endmodule