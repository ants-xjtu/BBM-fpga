`timescale 1ns / 1ps

module dram_cell_arbitrator_tb(

    );

    parameter DATA_WIDTH = 8;
    parameter PREFETCH_ADDR_WIDTH = 9;
    parameter DRAM_BUCKET_ADDR_WIDTH = 14;
    localparam DRAM_READ_META_WIDTH = DRAM_BUCKET_ADDR_WIDTH + PREFETCH_ADDR_WIDTH;

    // clock and reset
    reg clk;
    reg rst_n;
    // port 1
    reg [DATA_WIDTH-1:0] rdata_in_0;
    wire [DRAM_READ_META_WIDTH-1:0] read_meta_in_0;
    reg rdata_valid_in_0;
    wire rdata_rd_in_0;
    // port 2
    reg [DATA_WIDTH-1:0] rdata_in_1;
    wire [DRAM_READ_META_WIDTH-1:0] read_meta_in_1;
    reg rdata_valid_in_1;
    wire rdata_rd_in_1;
    // output
    wire [DATA_WIDTH-1:0] rdata_out;
    wire [DRAM_READ_META_WIDTH-1:0] read_meta_out;
    wire rdata_valid_out;
    reg rdata_rd_out;
    // start signal
    wire running;

    reg [PREFETCH_ADDR_WIDTH-1:0] prefetch_in_0;
    reg [PREFETCH_ADDR_WIDTH-1:0] prefetch_in_1;
    reg [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_bucket_in_0;
    reg [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_bucket_in_1;

    assign read_meta_in_0 = {dram_bucket_in_0, prefetch_in_0};
    assign read_meta_in_1 = {dram_bucket_in_1, prefetch_in_1};

    wire [PREFETCH_ADDR_WIDTH-1:0] prefetch_out;
    wire [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_bucket_out;

    assign {dram_bucket_out, prefetch_out} = read_meta_out;

    dram_cell_arbitrator #(
        .DATA_WIDTH(DATA_WIDTH),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH)
    ) UUT (
        .clk(clk),
        .rst_n(rst_n),
        .rdata_in_0(rdata_in_0),
        .read_meta_in_0(read_meta_in_0),
        .rdata_valid_in_0(rdata_valid_in_0),
        .rdata_rd_in_0(rdata_rd_in_0),
        .rdata_in_1(rdata_in_1),
        .read_meta_in_1(read_meta_in_1),
        .rdata_valid_in_1(rdata_valid_in_1),
        .rdata_rd_in_1(rdata_rd_in_1),
        .rdata_out(rdata_out),
        .read_meta_out(read_meta_out),
        .rdata_valid_out(rdata_valid_out),
        .rdata_rd_out(rdata_rd_out),
        .running(running)
    );

    always begin
        clk = 1;
        #5;
        clk = 0;
        #5;
    end

    initial begin
        $dumpfile("dram_cell_arbitrator_tb.vcd");
        $dumpvars(0, dram_cell_arbitrator_tb);
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            prefetch_in_0 <= 0;
            prefetch_in_1 <= 100;
            rdata_in_0 <= 8'h55;
            rdata_in_1 <= 8'haa;
            dram_bucket_in_0 <= 200;
            dram_bucket_in_1 <= 300;
        end
        else begin
            if (rdata_valid_in_0 && rdata_rd_in_0) begin
                prefetch_in_0 <= prefetch_in_0 + 1;
                rdata_in_0 <= rdata_in_0 + 1;
                dram_bucket_in_0 <= dram_bucket_in_0 + 1;
            end

            if (rdata_valid_in_1 && rdata_rd_in_1) begin
                prefetch_in_1 <= prefetch_in_1 + 1;
                rdata_in_1 <= rdata_in_1 + 1;
                dram_bucket_in_1 <= dram_bucket_in_1 + 1;
            end
        end
    end

    initial begin
        rst_n = 0;
        rdata_rd_out = 0;
        rdata_valid_in_0 = 0;
        rdata_valid_in_1 = 0;

        #11
        rst_n = 1;
        rdata_rd_out = 1;
    
        fork
            // test port 0
            begin
                #10;
                rdata_valid_in_0 = 1;

                #10;
                rdata_valid_in_0 = 0;

                #10;
                rdata_valid_in_0 = 1;

                #60;
                rdata_valid_in_0 = 0;
            end

            // test port 1
            begin
                #20;
                rdata_valid_in_1 = 1;

                #10;
                rdata_valid_in_1 = 0;

                #10;
                rdata_valid_in_1 = 1;

                #100;
                rdata_valid_in_1 = 0;
            end

            // test rdata rd
            begin
                #60;
                rdata_rd_out = 0;
                
                #10;
                rdata_rd_out = 1;

                #10;
                rdata_rd_out = 0;

                #20;
                rdata_rd_out = 1;
            end
        join

        #1000;
        $finish;
    end

endmodule