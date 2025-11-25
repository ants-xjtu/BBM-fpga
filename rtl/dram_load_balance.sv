`timescale 1ns / 1ps

module dram_load_balance #(
    parameter CELL_DATA_WIDTH = 4096,
    parameter TXN_DATA_WIDTH = 512,
    parameter HBM_DATA_WIDTH = 256,
    parameter AXI_PORT_WIDTH = 4,
    parameter AXI_PORT_NUM = 8,
    parameter BURST_LENGTH = 4,
    parameter REQ_TYPE_WIDTH = 1,
    parameter HBM_ADDR_WIDTH_PER_AXI_PORT = 23,
    localparam REQ_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + REQ_TYPE_WIDTH + BURST_LENGTH,
    parameter TCQ = 1
) (
    // clock and reset
    input clk,
    input rst_n,
    // data read from wbuffer
    input [CELL_DATA_WIDTH-1:0] wdata_in,
    input wdata_valid_in,
    output wdata_rd_in,
    // data write to dram
    output reg [TXN_DATA_WIDTH-1:0] wdata_out [0:AXI_PORT_NUM-1],
    output reg wdata_valid_out [0:AXI_PORT_NUM-1],
    input wdata_rd_out [0:AXI_PORT_NUM-1],
    // req from scheduler
    input [REQ_WIDTH-1:0] req_in,
    input req_valid_in,
    output req_rd_in,
    // req to dram
    output reg [REQ_WIDTH-1:0] req_out [0:AXI_PORT_NUM-1],
    output reg req_valid_out [0:AXI_PORT_NUM-1],
    input req_rd_out [0:AXI_PORT_NUM-1],
    // data read to port 
    output reg [CELL_DATA_WIDTH-1:0] rdata_out,
    output reg rdata_valid_out,
    input rdata_rd_out,
    // data read from dram
    input [TXN_DATA_WIDTH-1:0] rdata_in [0:AXI_PORT_NUM-1],
    input rdata_valid_in [0:AXI_PORT_NUM-1],
    output rdata_rd_in [0:AXI_PORT_NUM-1],
    // start signal
    output reg running
);

    wire wdata_in_reg_valid;
    reg wdata_in_reg_rd;

    wire rdata_in_reg_valid [0:AXI_PORT_NUM-1];
    reg rdata_in_reg_rd [0:AXI_PORT_NUM-1];
    
    wire req_in_reg_valid;
    reg req_in_reg_rd;

    wire [CELL_DATA_WIDTH-1:0] wdata_in_reg;
    wire [TXN_DATA_WIDTH-1:0] rdata_in_reg [0:AXI_PORT_NUM-1];
    wire [REQ_WIDTH-1:0] req_in_reg;

    wire [BURST_LENGTH-1:0] brust_len = (TXN_DATA_WIDTH / HBM_DATA_WIDTH) - 1;

    // skid buffer
    fwft_fifo #(
        .DATA_WIDTH(CELL_DATA_WIDTH),
        .DEPTH(2),
        .TYPE("distributed")
    ) wdata_skid_buffer_i (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // read port
        .rdata(wdata_in_reg),
        .rdata_valid(wdata_in_reg_valid),
        .rdata_rd(wdata_in_reg_rd),
        // write port
        .wdata(wdata_in),
        .wdata_valid(wdata_valid_in),
        .wdata_rd(wdata_rd_in)
    );

    fwft_fifo #(
        .DATA_WIDTH(REQ_WIDTH),
        .DEPTH(2),
        .TYPE("distributed")
    ) req_skid_buffer_i (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // read port
        .rdata(req_in_reg),
        .rdata_valid(req_in_reg_valid),
        .rdata_rd(req_in_reg_rd),
        // write port
        .wdata(req_in),
        .wdata_valid(req_valid_in),
        .wdata_rd(req_rd_in)
    );

    genvar k;
    generate
        for (k = 0; k < AXI_PORT_NUM; k++) begin
            fwft_fifo #(
                .DATA_WIDTH(TXN_DATA_WIDTH),
                .DEPTH(2),
                .TYPE("distributed")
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

    integer i;
    integer j;
    always @(*) begin
        for (i = 0, j = 0; i < AXI_PORT_NUM && j < CELL_DATA_WIDTH; i++, j+=TXN_DATA_WIDTH) begin
            wdata_out[i] = wdata_in_reg[j +: TXN_DATA_WIDTH];
            rdata_out[j +: TXN_DATA_WIDTH] = rdata_in_reg[i];
            req_out[i] = {req_in_reg[REQ_WIDTH-1:BURST_LENGTH+1], req_in_reg[BURST_LENGTH], brust_len};
        end
    end

    always @(*) begin
        wdata_in_reg_rd = 1;
        req_in_reg_rd = 1;
        for (i = 0; i < AXI_PORT_NUM; i++) begin
            if (~wdata_rd_out[i]) begin
                wdata_in_reg_rd = 0;
                break;
            end
        end
        for (i = 0; i < AXI_PORT_NUM; i++) begin
            if (~req_rd_out[i]) begin
                req_in_reg_rd = 0;
                break;
            end
        end
    end

    always @(*) begin
        for (i = 0; i < AXI_PORT_NUM; i++) begin
            wdata_valid_out[i] = wdata_in_reg_valid && wdata_in_reg_rd;
            req_valid_out[i] = req_in_reg_valid && req_in_reg_rd;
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
                break;
            end
        end
    end

    // always @(posedge clk) begin
    //     if (~rst_n) begin
    //         wdata_in_reg_valid <= #TCQ 0;
    //         req_in_reg_valid <= #TCQ 0;
    //     end
    //     else begin
    //         if (wdata_rd_in) begin
    //             if (wdata_valid_in) begin
    //                 wdata_in_reg <= #TCQ wdata_in;
    //                 wdata_in_reg_valid <= #TCQ 1;
    //             end
    //             else begin
    //                 wdata_in_reg_valid <= #TCQ 0;
    //             end
    //         end
    //         if (req_rd_in) begin
    //             if (req_valid_in) begin
    //                 req_in_reg <= #TCQ req_in;
    //                 req_in_reg_valid <= #TCQ 1;
    //             end
    //             else begin
    //                 req_in_reg_valid <= #TCQ 0;
    //             end
    //         end
    //     end
    // end

    // always @(posedge clk) begin
    //     if (~rst_n) begin
    //         for (i = 0; i < AXI_PORT_NUM; i++) begin
    //             rdata_in_reg_valid[i] <= #TCQ 0;
    //         end
    //     end
    //     else begin
    //         for (i = 0; i < AXI_PORT_NUM; i++) begin
    //             if (rdata_rd_in[i]) begin
    //                 if (rdata_valid_in[i]) begin
    //                     rdata_in_reg_valid[i] <= #TCQ 1;
    //                     rdata_in_reg[i] <= #TCQ rdata_in[i];
    //                 end
    //                 else begin
    //                     rdata_in_reg_valid[i] <= #TCQ 0;
    //                 end
    //             end
    //         end
    //     end
    // end

    always @(posedge clk) begin
        if (~rst_n) begin
            running <= #TCQ 0;
        end
        else begin
            running <= #TCQ 1;
        end
    end

endmodule