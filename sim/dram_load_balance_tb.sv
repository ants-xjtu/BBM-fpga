`timescale 1ns / 1ps

module dram_load_balance_tb (

);
    
    parameter CELL_DATA_WIDTH = 8;
    parameter TXN_DATA_WIDTH = 8;
    parameter HBM_DATA_WIDTH = 4;
    parameter AXI_PORT_NUM = 4;
    parameter AXI_PORT_WIDTH = 4;
    parameter BURST_LENGTH = 4;
    parameter HBM_ADDR_WIDTH_PER_AXI_PORT = 23;
    parameter DRAM_BUCKET_ADDR_WIDTH = 14;
    parameter PACKED_CELL_NUM = 4;
    parameter REQ_WIDTH = DRAM_BUCKET_ADDR_WIDTH + 1;
    parameter AXI_REQ_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + BURST_LENGTH + 1;

    // clock and reset
    reg clk;
    reg rst_n;
    // data read from wbuffer
    reg [CELL_DATA_WIDTH*PACKED_CELL_NUM-1:0] wdata_in;
    reg wdata_valid_in;
    wire wdata_rd_in;
    // data write to dram
    wire [TXN_DATA_WIDTH-1:0] wdata_out [0:AXI_PORT_NUM-1];
    wire wdata_valid_out [0:AXI_PORT_NUM-1];
    reg wdata_rd_out [0:AXI_PORT_NUM-1];
    // req from scheduler
    wire [REQ_WIDTH-1:0] req_in;
    reg req_valid_in;
    wire req_rd_in;
    // req to dram
    wire [AXI_REQ_WIDTH-1:0] req_out [0:AXI_PORT_NUM-1];
    wire req_valid_out [0:AXI_PORT_NUM-1];
    reg req_rd_out [0:AXI_PORT_NUM-1];
    // data read to port 
    wire [CELL_DATA_WIDTH-1:0] rdata_out;
    wire rdata_valid_out;
    reg rdata_rd_out;
    // data read from dram
    reg [TXN_DATA_WIDTH-1:0] rdata_in [0:AXI_PORT_NUM-1];
    reg rdata_valid_in [0:AXI_PORT_NUM-1];
    wire rdata_rd_in [0:AXI_PORT_NUM-1];
    // start signal
    wire running;

    reg [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] hbm_addr_in = 0;
    reg req_type_in = 0;

    reg [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] hbm_addr_out [0:AXI_PORT_NUM-1];
    reg req_type_out [0:AXI_PORT_NUM-1];

    assign req_in = {hbm_addr_in, req_type_in};

    integer i;
    always @(*) begin
        for (i = 0; i < AXI_PORT_NUM; i++) begin
            {>>{hbm_addr_out[i], req_type_out[i]}} = req_out[i];
        end
    end

    dram_load_balance #(
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .TXN_DATA_WIDTH(TXN_DATA_WIDTH),
        .HBM_DATA_WIDTH(HBM_DATA_WIDTH),
        .AXI_PORT_NUM(AXI_PORT_NUM),
        .AXI_PORT_WIDTH(AXI_PORT_WIDTH),
        .BURST_LENGTH(BURST_LENGTH),
        .HBM_ADDR_WIDTH_PER_AXI_PORT(HBM_ADDR_WIDTH_PER_AXI_PORT),
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .PACKED_CELL_NUM(PACKED_CELL_NUM)
    ) UUT (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // data read from wbuffer
        .wdata_in(wdata_in),
        .wdata_valid_in(wdata_valid_in),
        .wdata_rd_in(wdata_rd_in),
        // data write to dram
        .wdata_out(wdata_out),
        .wdata_valid_out(wdata_valid_out),
        .wdata_rd_out(wdata_rd_out),
        // req from scheduler
        .req_in(req_in),
        .req_valid_in(req_valid_in),
        .req_rd_in(req_rd_in),
        // req to dram
        .req_out(req_out),
        .req_valid_out(req_valid_out),
        .req_rd_out(req_rd_out),
        // data read to port
        .rdata_out(rdata_out),
        .rdata_valid_out(rdata_valid_out),
        .rdata_rd_out(rdata_rd_out),
        // data read from dram
        .rdata_in(rdata_in),
        .rdata_valid_in(rdata_valid_in),
        .rdata_rd_in(rdata_rd_in),
        // start signal
        .running(running)
    );

    always begin
        clk = 1'b1;
        #5;
        clk = 1'b0;
        #5;
    end
    
    initial begin
        $dumpfile("dram_load_balance_tb.vcd");
        $dumpvars(0, dram_load_balance_tb);
    end

    initial begin
        rst_n = 0;
        req_valid_in = 0;
        wdata_valid_in = 0;
        rdata_rd_out = 1;
        for (i = 0; i < AXI_PORT_NUM; i++) begin
            req_rd_out[i] = 1;
            wdata_rd_out[i] = 1;
            rdata_valid_in[i] = 0;
        end

        #11
        rst_n = 1;

        #10
        fork
            // wdata
            begin
                wdata_valid_in = 1;
                wdata_in = 32'h11223344;
                #10;
                wdata_valid_in = 1;
                wdata_in = 32'h12345678;
                #20
                wdata_valid_in = 0;
                #30
                wdata_valid_in = 1;
                wdata_in = 32'h55667788;
                #10
                wdata_valid_in = 1;
                wdata_in = 32'h13572468;
                #30
                wdata_valid_in = 0;
            end

            // wdata rd
            begin
                #10
                wdata_rd_out[0] = 0;
                wdata_rd_out[1] = 0;
                wdata_rd_out[2] = 0;
                wdata_rd_out[3] = 0;
                #10
                wdata_rd_out[0] = 1;
                wdata_rd_out[1] = 1;
                wdata_rd_out[2] = 1;
                wdata_rd_out[3] = 1;

                #10
                wdata_rd_out[0] = 0;
                wdata_rd_out[1] = 0;
                wdata_rd_out[2] = 0;
                wdata_rd_out[3] = 0;
                #10
                wdata_rd_out[0] = 1;
                wdata_rd_out[1] = 1;
                wdata_rd_out[2] = 1;
                wdata_rd_out[3] = 1;

                #20

                #10
                wdata_rd_out[0] = 0;
                wdata_rd_out[1] = 0;
                wdata_rd_out[2] = 0;
                wdata_rd_out[3] = 0;
                #10
                wdata_rd_out[0] = 1;
                wdata_rd_out[1] = 1;
                wdata_rd_out[2] = 0;
                wdata_rd_out[3] = 1;
                #10
                wdata_rd_out[0] = 1;
                wdata_rd_out[1] = 1;
                wdata_rd_out[2] = 1;
                wdata_rd_out[3] = 1;
                #10
                wdata_rd_out[0] = 0;
                wdata_rd_out[1] = 0;
                wdata_rd_out[2] = 0;
                wdata_rd_out[3] = 0;
                #10
                wdata_rd_out[0] = 1;
                wdata_rd_out[1] = 1;
                wdata_rd_out[2] = 1;
                wdata_rd_out[3] = 1;
            end

            // req
            begin
                req_valid_in = 1;
                req_type_in = 0;
                hbm_addr_in = 1000;
                #10;
                req_valid_in = 1;
                req_type_in = 0;
                hbm_addr_in = 2000;
                #10;
                req_valid_in = 0;

                #10
                req_valid_in = 1;
                req_type_in = 1;
                hbm_addr_in = 3000;
                #10
                req_valid_in = 1;
                req_type_in = 1;
                hbm_addr_in = 4000;
                #20
                req_valid_in = 0;
            end

            // req rd
            begin
                #10
                req_rd_out[0] = 1;
                req_rd_out[1] = 1;
                req_rd_out[2] = 1;
                req_rd_out[3] = 1;
                #10
                req_rd_out[0] = 1;
                req_rd_out[1] = 1;
                req_rd_out[2] = 1;
                req_rd_out[3] = 1;
                #10
                req_rd_out[0] = 1;
                req_rd_out[1] = 1;
                req_rd_out[2] = 1;
                req_rd_out[3] = 1;
                #10
                req_rd_out[0] = 0;
                req_rd_out[1] = 1;
                req_rd_out[2] = 1;
                req_rd_out[3] = 0;
                #10
                req_rd_out[0] = 1;
                req_rd_out[1] = 1;
                req_rd_out[2] = 1;
                req_rd_out[3] = 1;
            end

            // rdata
            begin
                rdata_in[0] = 8'h11;
                rdata_in[1] = 8'h22;
                rdata_in[2] = 8'h33;
                rdata_in[3] = 8'h44;

                rdata_valid_in[0] = 1;
                rdata_valid_in[1] = 1;
                rdata_valid_in[2] = 1;
                rdata_valid_in[3] = 1;
                #10
                rdata_valid_in[0] = 0;
                rdata_valid_in[1] = 0;
                rdata_valid_in[2] = 0;
                rdata_valid_in[3] = 0;
                #10
                rdata_in[0] = 8'h12;
                rdata_in[1] = 8'h34;
                rdata_in[2] = 8'h56;
                rdata_in[3] = 8'h78;

                rdata_valid_in[0] = 1;
                rdata_valid_in[1] = 1;
                rdata_valid_in[2] = 1;
                rdata_valid_in[3] = 1;
                #10
                rdata_valid_in[0] = 0;
                rdata_valid_in[1] = 0;
                rdata_valid_in[2] = 0;
                rdata_valid_in[3] = 0;
                #20
                rdata_in[0] = 8'h55;
                rdata_in[2] = 8'h77;
                rdata_in[3] = 8'h88;
                rdata_valid_in[0] = 1;
                rdata_valid_in[1] = 0;
                rdata_valid_in[2] = 1;
                rdata_valid_in[3] = 1;
                #10
                rdata_in[1] = 8'h66;
                rdata_valid_in[0] = 1;
                rdata_valid_in[1] = 1;
                rdata_valid_in[2] = 1;
                rdata_valid_in[3] = 1;
                #10
                rdata_valid_in[0] = 0;
                rdata_valid_in[1] = 0;
                rdata_valid_in[2] = 0;
                rdata_valid_in[3] = 0;
                #10
                rdata_in[0] = 8'h13;
                rdata_in[1] = 8'h57;
                rdata_in[2] = 8'h24;
                rdata_in[3] = 8'h68;

                rdata_valid_in[0] = 1;
                rdata_valid_in[1] = 1;
                rdata_valid_in[2] = 1;
                rdata_valid_in[3] = 1;
                #10
                rdata_valid_in[0] = 0;
                rdata_valid_in[1] = 0;
                rdata_valid_in[2] = 0;
                rdata_valid_in[3] = 0;

            end

            // rdata rd
            begin
                #80
                rdata_rd_out = 0;
                #10
                rdata_rd_out = 1;
            end
        join

    end

endmodule