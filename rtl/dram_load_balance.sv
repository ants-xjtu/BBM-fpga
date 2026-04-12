`timescale 1ns / 1ps

module dram_load_balance #(
    parameter CELL_DATA_WIDTH = 4096,
    parameter TXN_DATA_WIDTH = 4096,
    parameter HBM_DATA_WIDTH = 256,
    parameter AXI_PORT_WIDTH = 4,
    parameter AXI_PORT_NUM = 8,
    parameter BURST_LENGTH = 4,
    parameter HBM_ADDR_WIDTH_PER_AXI_PORT = 23,
    parameter DRAM_BUCKET_ADDR_WIDTH = 14,
    parameter PACKED_CELL_NUM = 16,
    localparam REQ_WIDTH = DRAM_BUCKET_ADDR_WIDTH + 1,
    localparam AXI_REQ_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + BURST_LENGTH + 1,
    parameter TCQ = 1
) (
    // clock and reset
    input clk,
    input rst_n,
    // data read from wbuffer
    input [CELL_DATA_WIDTH*PACKED_CELL_NUM-1:0] wdata_in,
    input wdata_valid_in,
    output reg wdata_rd_in,
    // data write to dram
    output [TXN_DATA_WIDTH-1:0] wdata_out [0:AXI_PORT_NUM-1],
    output wdata_valid_out [0:AXI_PORT_NUM-1],
    input wdata_rd_out [0:AXI_PORT_NUM-1],
    // req from scheduler
    input [REQ_WIDTH-1:0] req_in,
    input req_valid_in,
    output reg req_rd_in,
    // req to dram
    output [AXI_REQ_WIDTH-1:0] req_out [0:AXI_PORT_NUM-1],
    output req_valid_out [0:AXI_PORT_NUM-1],
    input req_rd_out [0:AXI_PORT_NUM-1],
    // data read to port
    output reg [CELL_DATA_WIDTH*PACKED_CELL_NUM-1:0] rdata_out,
    output reg rdata_valid_out,
    input rdata_rd_out,
    // data read from dram
    input [TXN_DATA_WIDTH-1:0] rdata_in [0:AXI_PORT_NUM-1],
    input rdata_valid_in [0:AXI_PORT_NUM-1],
    output rdata_rd_in [0:AXI_PORT_NUM-1],
    // start signal
    output reg running
);

    // wdata in
    wire wdata_rd [0:AXI_PORT_NUM-1];

    // rdata
    wire rdata_in_reg_valid [0:AXI_PORT_NUM-1];
    reg rdata_in_reg_rd [0:AXI_PORT_NUM-1];
    wire [TXN_DATA_WIDTH-1:0] rdata_in_reg [0:AXI_PORT_NUM-1];

    // req
    wire req_rd [0:AXI_PORT_NUM-1];

    wire [BURST_LENGTH-1:0] burst_len = (TXN_DATA_WIDTH / HBM_DATA_WIDTH) - 1;

    wire [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] req_dram_addr;
    wire [DRAM_BUCKET_ADDR_WIDTH-1:0] req_bucket_addr;
    wire req_type;
    
    assign {req_bucket_addr, req_type} = req_in;
    assign req_dram_addr = {req_bucket_addr, {BURST_LENGTH{1'b0}}};

    genvar k;
    integer i;
    integer j;

    generate
        for (k = 0; k < AXI_PORT_NUM; k++) begin: wdata_skid_buffer_blk
            // skid buffer
            fwft_fifo #(
                .DATA_WIDTH(CELL_DATA_WIDTH),
                .DEPTH(2),
                .TYPE("distributed"),
                .TCQ(TCQ)
            ) wdata_skid_buffer_i (
                // clock and reset
                .clk(clk),
                .rst_n(rst_n),
                // read port
                .rdata(wdata_out[k]),
                .rdata_valid(wdata_valid_out[k]),
                .rdata_rd(wdata_rd_out[k]),
                // write port
                .wdata(wdata_in[k*CELL_DATA_WIDTH+:CELL_DATA_WIDTH]),
                .wdata_valid(wdata_valid_in & wdata_rd_in),
                .wdata_rd(wdata_rd[k])
            );
        end
    endgenerate

    always @(*) begin
        wdata_rd_in = 1;
        for (i = 0; i < AXI_PORT_NUM; i++) begin
            if (~wdata_rd[i]) begin
                wdata_rd_in = 0;
            end
        end
    end

    generate
        for (k = 0; k < AXI_PORT_NUM; k++) begin: req_skid_buffer_blk
            fwft_fifo #(
                .DATA_WIDTH(AXI_REQ_WIDTH),
                .DEPTH(2),
                .TYPE("distributed"),
                .TCQ(TCQ)
            ) req_skid_buffer_i (
                // clock and reset
                .clk(clk),
                .rst_n(rst_n),
                // read port
                .rdata(req_out[k]),
                .rdata_valid(req_valid_out[k]),
                .rdata_rd(req_rd_out[k]),
                // write port
                .wdata({req_dram_addr, burst_len, req_type}),
                .wdata_valid(req_valid_in & req_rd_in),
                .wdata_rd(req_rd[k])
            );
        end
    endgenerate

    always @(*) begin
        req_rd_in = 1;
        for (i = 0; i < AXI_PORT_NUM; i++) begin
            if (~req_rd[i]) begin
                req_rd_in = 0;
            end
        end
    end

    generate
        for (k = 0; k < AXI_PORT_NUM; k++) begin
            fwft_fifo #(
                .DATA_WIDTH(TXN_DATA_WIDTH),
                .DEPTH(2),
                .TYPE("distributed"),
                .TCQ(TCQ)
            ) rdata_skid_buffer_i (
                // clock and reset
                .clk(clk),
                .rst_n(rst_n),
                // read port
                .rdata(rdata_in_reg[k]),
                .rdata_valid(rdata_in_reg_valid[k]),
                .rdata_rd(rdata_in_reg_rd[k]),
                // write port
                .wdata(rdata_in[k]),
                .wdata_valid(rdata_valid_in[k]),
                .wdata_rd(rdata_rd_in[k])
            );
        end
    endgenerate
    
    always @(*) begin
        for (i = 0, j = 0; i < AXI_PORT_NUM && j < CELL_DATA_WIDTH; i++, j+=TXN_DATA_WIDTH) begin
            rdata_out[j +: TXN_DATA_WIDTH] = rdata_in_reg[i];
        end
    end

    always @(*) begin
        for (i = 0; i < AXI_PORT_NUM; i++) begin
            rdata_in_reg_rd[i] = rdata_valid_out & rdata_rd_out;
        end
    end

    always @(*) begin
        rdata_valid_out = 1;
        for (i = 0; i < AXI_PORT_NUM; i++) begin
            if (~rdata_in_reg_valid[i]) begin
                rdata_valid_out = 0;
            end
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            running <= #TCQ 0;
        end
        else begin
            running <= #TCQ 1;
        end
    end

endmodule
