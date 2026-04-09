`timescale 1ns / 1ps

module dram_enqueue_tb #(
    
);
    
    parameter CELL_DATA_WIDTH = 8;
    parameter PORT_WIDTH = 4;
    parameter CELL_NUM_WIDTH = 5;
    parameter DRAM_BUCKET_ADDR_WIDTH = 4;
    parameter HBM_ADDR_WIDTH_PER_AXI_PORT = 23;
    parameter WBUFFER_ADDR_WIDTH = 6;
    parameter PACKED_CELL_NUM = 6;

    // clock and reset
    reg clk;
    reg rst_n;
    // cell in
    reg dram_write_en;
    reg [CELL_DATA_WIDTH-1:0] cell_sram_to_dram;
    reg [PORT_WIDTH-1:0] cell_sram_to_dram_port;
    // dram bucket addr alloc
    reg [DRAM_BUCKET_ADDR_WIDTH-1:0] next_dram_bucket_addr;
    wire alloc_dram_bucket;
    // wbuffer alloc
    reg [WBUFFER_ADDR_WIDTH-1:0] next_wbuffer_addr;
    wire alloc_wbuffer;
    // data to wbuffer
    wire [CELL_DATA_WIDTH-1:0] cell_write_out;
    wire wr_en;
    wire [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] wr_dram_addr;
    wire [WBUFFER_ADDR_WIDTH-1:0] wr_wbuffer_addr;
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
        .PORT_WIDTH(PORT_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .HBM_ADDR_WIDTH_PER_AXI_PORT(HBM_ADDR_WIDTH_PER_AXI_PORT),
        .WBUFFER_ADDR_WIDTH(WBUFFER_ADDR_WIDTH),
        .PACKED_CELL_NUM(PACKED_CELL_NUM)
    ) UUT (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // cell in
        .dram_write_en(dram_write_en),
        .cell_sram_to_dram(cell_sram_to_dram),
        .cell_sram_to_dram_port(cell_sram_to_dram_port),
        // dram bucket addr alloc
        .next_dram_bucket_addr(next_dram_bucket_addr),
        .alloc_dram_bucket(alloc_dram_bucket),
        // wbuffer alloc
        .next_wbuffer_addr(next_wbuffer_addr),
        .alloc_wbuffer(alloc_wbuffer),
        // data to wbuffer
        .cell_write_out(cell_write_out),
        .wr_en(wr_en),
        .wr_dram_addr(wr_dram_addr),
        .wr_wbuffer_addr(wr_wbuffer_addr),
        // dram enqueue
        .dram_enqueue(dram_enqueue),
        .dram_enqueue_port(dram_enqueue_port),
        .dram_enqueue_cell_num(dram_enqueue_cell_num),
        .dram_enqueue_bucket(dram_enqueue_bucket),
        .dram_enqueue_wbuffer(dram_enqueue_wbuffer),
        // start signal
        .running(running)
    );

    dram_bucket_list #(
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH)
    ) dram_bucket_list_i (
        .clk(clk),
        .rst_n(rst_n),
        .alloc_en(alloc_dram_bucket),
        .next_dram_bucket_addr(next_dram_bucket_addr)
    );

    always @(posedge clk) begin
        if (~rst_n) begin
            cell_sram_to_dram <= {CELL_DATA_WIDTH/2{2'b01}};
        end
        else begin
            cell_sram_to_dram <= cell_sram_to_dram + 1;
        end
    end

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

    always @(posedge clk) begin
        if (~rst_n) begin
            next_wbuffer_addr <= 0;
        end
        else begin
            if (alloc_wbuffer) begin
                next_wbuffer_addr <= next_wbuffer_addr + 1;
            end
        end
    end

    initial begin
        rst_n = 0;
        dram_write_en = 0;

        #11;
        rst_n = 1;

        #10;
        fork
            // cell in
            begin
                repeat (PACKED_CELL_NUM) begin
                    dram_write_en = 1;
                    cell_sram_to_dram_port = 0;
                    #10;
                end
                dram_write_en = 0;
                
                #20;
                repeat (PACKED_CELL_NUM) begin
                    dram_write_en = 1;
                    cell_sram_to_dram_port = 1;
                    #10;
                end

                repeat (PACKED_CELL_NUM) begin
                    dram_write_en = 1;
                    cell_sram_to_dram_port = 2;
                    #10;
                end

                repeat (PACKED_CELL_NUM) begin
                    dram_write_en = 1;
                    cell_sram_to_dram_port = 3;
                    #10;
                end
                dram_write_en = 0;
            end
        join
    end

endmodule