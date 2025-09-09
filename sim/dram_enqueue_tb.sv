`timescale 1ns / 1ps

module dram_enqueue_tb #(
    
);
    
    parameter CELL_DATA_WIDTH = 4096;
    parameter PORT_NUM = 16;
    parameter PORT_WIDTH = 4;
    parameter CELL_NUM_WIDTH = 5;
    parameter DRAM_BUCKET_ADDR_WIDTH = 16;
    parameter HBM_ADDR_WIDTH_PER_AXI_PORT = 23;
    parameter WBUFFER_ADDR_WIDTH = 8;
    parameter PACKED_CELL_NUM = 10;

    // clock and reset
    reg clk;
    reg rst_n;
    // cell in
    reg dram_write_en;
    wire dram_write_rd;
    reg [CELL_DATA_WIDTH-1:0] cell_sram_to_dram;
    reg [PORT_WIDTH-1:0] cell_sram_to_dram_port;
    // dram bucket addr alloc
    reg [DRAM_BUCKET_ADDR_WIDTH-1:0] next_dram_bucket_addr;
    wire alloc_dram_bucket;
    // data to wbuffer
    wire [CELL_DATA_WIDTH-1:0] cell_write_out;
    wire wr_en;
    wire [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] wr_dram_addr;
    reg [WBUFFER_ADDR_WIDTH-1:0] next_wbuffer_addr;
    reg wr_rd;
    // dram enqueue
    wire dram_enqueue;
    wire [PORT_WIDTH-1:0] dram_enqueue_port;
    wire [CELL_NUM_WIDTH-1:0] dram_enqueue_cell_num;
    wire [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_enqueue_bucket;
    wire [WBUFFER_ADDR_WIDTH-1:0] dram_enqueue_wbuffer;
    // start signal
    wire running;

    dram_enqueue #(
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .PORT_NUM(PORT_NUM),
        .PORT_WIDTH(PORT_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .WBUFFER_ADDR_WIDTH(WBUFFER_ADDR_WIDTH),
        .PACKED_CELL_NUM(PACKED_CELL_NUM)
    ) UUT (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // cell in
        .dram_write_en(dram_write_en),
        .dram_write_rd(dram_write_rd),
        .cell_sram_to_dram(cell_sram_to_dram),
        .cell_sram_to_dram_port(cell_sram_to_dram_port),
        // dram bucket addr alloc
        .next_dram_bucket_addr(next_dram_bucket_addr),
        .alloc_dram_bucket(alloc_dram_bucket),
        // data to wbuffer
        .cell_write_out(cell_write_out),
        .wr_en(wr_en),
        .wr_dram_addr(wr_dram_addr),
        .next_wbuffer_addr(next_wbuffer_addr),
        .wr_rd(wr_rd),
        // dram enqueue
        .dram_enqueue(dram_enqueue),
        .dram_enqueue_port(dram_enqueue_port),
        .dram_enqueue_cell_num(dram_enqueue_cell_num),
        .dram_enqueue_bucket(dram_enqueue_bucket),
        .dram_enqueue_wbuffer(dram_enqueue_wbuffer),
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
        $dumpfile("dram_enqueue_tb.vcd");
        $dumpvars(0, dram_enqueue_tb);
    end

    initial begin
        rst_n = 0;
        dram_write_en = 0;
        cell_sram_to_dram = {CELL_DATA_WIDTH/2{2'b01}};
        next_dram_bucket_addr = 0;
        next_wbuffer_addr = 0;
        wr_rd = 1;

        #11;
        rst_n = 1;

        #10;
        fork
            // cell in
            begin
                repeat (10) begin
                    dram_write_en = 1;
                    cell_sram_to_dram_port = 0;
                    #10;
                end
                dram_write_en = 0;
                
                #20;
                repeat (10) begin
                    dram_write_en = 1;
                    cell_sram_to_dram_port = 1;
                    #10;
                end

                repeat (10) begin
                    dram_write_en = 1;
                    cell_sram_to_dram_port = 2;
                    #10;
                end

                repeat (19) begin
                    dram_write_en = 1;
                    cell_sram_to_dram_port = 3;
                    #10;
                end
                dram_write_en = 0;
            end

            // dram bucket addr
            begin
                #50;
                next_dram_bucket_addr += 1; // 1
                #120;
                next_dram_bucket_addr += 1; // 2
                #100;
                next_dram_bucket_addr += 1; // 3
                #100;
                next_dram_bucket_addr += 1; // 4
            end

            // wbuffer addr
            begin
                #20;
                repeat (10) begin
                    next_wbuffer_addr += 1;
                    #10;
                end

                #20;
                repeat (20) begin
                    next_wbuffer_addr += 1;
                    #10;
                end

                #10;
                repeat (10) begin
                    next_wbuffer_addr += 1;
                    #20;
                end
            end

            // wr rd
            begin
                #330;
                repeat (10) begin
                    wr_rd = 0;
                    #10;
                    wr_rd = 1;
                    #10;
                end
            end
        join

    end

endmodule