`timescale 1ns / 1ps

module dram_dequeue_tb (
    
);

    parameter PORT_NUM = 4;
    parameter PORT_WIDTH = 4;
    parameter CELL_NUM_WIDTH = 5;
    parameter DRAM_BUCKET_ADDR_WIDTH = 4;
    parameter HBM_ADDR_WIDTH_PER_AXI_PORT = 23;
    parameter CELL_ID_WIDTH = 8;
    parameter PREFETCH_ADDR_WIDTH = 8;
    parameter PACKED_CELL_NUM = 6;

    // clock and reset
    reg clk;
    reg rst_n;
    // dram dequeue
    reg dram_read_en;
    reg [PORT_WIDTH-1:0] dram_dequeue_port;
    reg [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_dequeue_bucket;
    reg [CELL_ID_WIDTH-1:0] dram_dequeue_cell_id;
    reg [PREFETCH_ADDR_WIDTH-1:0] dram_dequeue_prefetch_buffer;
    wire dram_dequeue;
    wire [PORT_WIDTH-1:0] dram_dequeue_port_out;
    // dram read req
    wire rd_en;
    wire [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] rd_dram_addr;
    wire [PREFETCH_ADDR_WIDTH-1:0] rd_prefetch_addr;
    wire [CELL_ID_WIDTH-1:0] rd_cell_id;
    // running
    wire running;

    dram_dequeue #(
        .PORT_NUM(PORT_NUM),
        .PORT_WIDTH(PORT_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .HBM_ADDR_WIDTH_PER_AXI_PORT(HBM_ADDR_WIDTH_PER_AXI_PORT),
        .CELL_ID_WIDTH(CELL_ID_WIDTH),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .PACKED_CELL_NUM(PACKED_CELL_NUM)
    ) UUT (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // dram dequeue
        .dram_read_en(dram_read_en),
        .dram_dequeue_port(dram_dequeue_port),
        .dram_dequeue_bucket(dram_dequeue_bucket),
        .dram_dequeue_cell_id(dram_dequeue_cell_id),
        .dram_dequeue_prefetch_buffer(dram_dequeue_prefetch_buffer),
        .dram_dequeue(dram_dequeue),
        .dram_dequeue_port_out(dram_dequeue_port_out),
        // dram read req
        .rd_en(rd_en),
        .rd_dram_addr(rd_dram_addr),
        .rd_prefetch_addr(rd_prefetch_addr),
        .rd_cell_id(rd_cell_id),
        // running
        .running(running)
    );

    always begin
        clk = 1;
        #5;
        clk = 0;
        #5;
    end

    initial begin
        $dumpfile("dram_dequeue_tb.vcd");
        $dumpvars(0, dram_dequeue_tb);
    end

    initial begin
        rst_n = 0;
        dram_read_en = 0;
        dram_dequeue_cell_id = 0;
        dram_dequeue_prefetch_buffer = 0;

        #11
        rst_n = 1;

        #10;
        fork
            begin
                repeat (PACKED_CELL_NUM) begin
                    dram_read_en = 1;
                    dram_dequeue_port = 0;
                    dram_dequeue_bucket = 0;
                    dram_dequeue_cell_id += 1;
                    dram_dequeue_prefetch_buffer += 1;
                    #10;
                end
                dram_read_en = 0;

                #20
                repeat (PACKED_CELL_NUM) begin
                    dram_read_en = 1;
                    dram_dequeue_port = 1;
                    dram_dequeue_bucket = 1;
                    dram_dequeue_cell_id += 1;
                    dram_dequeue_prefetch_buffer += 1;
                    #10;
                end

                repeat (PACKED_CELL_NUM) begin
                    dram_read_en = 1;
                    dram_dequeue_port = 2;
                    dram_dequeue_bucket = 2;
                    dram_dequeue_cell_id += 1;
                    dram_dequeue_prefetch_buffer += 1;
                    #10;
                end

                repeat (PACKED_CELL_NUM) begin
                    dram_read_en = 1;
                    dram_dequeue_port = 3;
                    dram_dequeue_bucket = 3;
                    dram_dequeue_cell_id += 1;
                    dram_dequeue_prefetch_buffer += 1;
                    #10;
                end
                dram_read_en = 0;
            end
        join
    end

endmodule