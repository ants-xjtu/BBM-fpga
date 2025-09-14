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
    output reg wdata_rd_in,
    // data write to dram
    output reg [TXN_DATA_WIDTH-1:0] wdata_out [0:AXI_PORT_NUM-1],
    output reg wdata_valid_out [0:AXI_PORT_NUM-1],
    input wdata_rd_out [0:AXI_PORT_NUM-1],
    // req from scheduler
    input [REQ_WIDTH-1:0] req_in,
    input req_valid_in,
    output reg req_rd_in,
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
    output reg rdata_rd_in [0:AXI_PORT_NUM-1],
    // start signal
    output reg running
);

    // internal reg
    // need reset
    reg wdata_in_reg_valid;
    reg rdata_in_reg_valid [0:AXI_PORT_NUM-1];
    reg req_in_reg_valid;
    // do not need reset
    reg [CELL_DATA_WIDTH-1:0] wdata_in_reg = 0;
    reg [TXN_DATA_WIDTH-1:0] rdata_in_reg [0:AXI_PORT_NUM-1] = '{default: 0};
    reg [REQ_WIDTH-1:0] req_in_reg = 0;

    wire [BURST_LENGTH-1:0] brust_len = (TXN_DATA_WIDTH / HBM_DATA_WIDTH) - 1;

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
        wdata_rd_in = 1;
        req_rd_in = 1;
        for (i = 0; i < AXI_PORT_NUM; i++) begin
            if (~wdata_rd_out[i]) begin
                wdata_rd_in = 0;
                break;
            end
        end
        for (i = 0; i < AXI_PORT_NUM; i++) begin
            if (~req_rd_out[i]) begin
                req_rd_in = 0;
                break;
            end
        end
    end

    always @(*) begin
        for (i = 0; i < AXI_PORT_NUM; i++) begin
            wdata_valid_out[i] = wdata_in_reg_valid && wdata_rd_in;
            req_valid_out[i] = req_in_reg_valid && req_rd_out[i];
        end
    end

    always @(*) begin
        for (i = 0; i < AXI_PORT_NUM; i++) begin
            if (~rdata_in_reg_valid[i]) begin
                rdata_rd_in[i] = 1'b1;
            end
            else begin
                rdata_rd_in[i] = rdata_valid_out & rdata_rd_out;
            end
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

    always @(posedge clk) begin
        if (~rst_n) begin
            wdata_in_reg_valid <= #TCQ 0;
            req_in_reg_valid <= #TCQ 0;
        end
        else begin
            if (wdata_rd_in) begin
                if (wdata_valid_in) begin
                    wdata_in_reg <= #TCQ wdata_in;
                    wdata_in_reg_valid <= #TCQ 1;
                end
                else begin
                    wdata_in_reg_valid <= #TCQ 0;
                end
            end
            if (req_rd_in) begin
                if (req_valid_in) begin
                    req_in_reg <= #TCQ req_in;
                    req_in_reg_valid <= #TCQ 1;
                end
                else begin
                    req_in_reg_valid <= #TCQ 0;
                end
            end
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            for (i = 0; i < AXI_PORT_NUM; i++) begin
                rdata_in_reg_valid[i] <= #TCQ 0;
            end
        end
        else begin
            for (i = 0; i < AXI_PORT_NUM; i++) begin
                if (rdata_rd_in[i]) begin
                    if (rdata_valid_in[i]) begin
                        rdata_in_reg_valid[i] <= #TCQ 1;
                        rdata_in_reg[i] <= #TCQ rdata_in[i];
                    end
                    else begin
                        rdata_in_reg_valid[i] <= #TCQ 0;
                    end
                end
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