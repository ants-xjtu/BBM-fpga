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
    localparam REQ_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + 1,
    localparam AXI_REQ_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + BURST_LENGTH + 1,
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

    localparam READ = 1'b0;
    localparam WRITE = 1'b1;
    localparam PORT_SEL_WIDTH = (AXI_PORT_NUM <= 1) ? 1 : $clog2(AXI_PORT_NUM);

    wire [BURST_LENGTH-1:0] burst_len = (TXN_DATA_WIDTH / HBM_DATA_WIDTH) - 1;
    wire [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] req_dram_addr;
    wire req_type;
    wire [AXI_REQ_WIDTH-1:0] req_local;
    reg [PORT_SEL_WIDTH-1:0] req_cnt;
    reg [PORT_SEL_WIDTH-1:0] wdata_cnt;
    reg [PORT_SEL_WIDTH-1:0] rdata_cnt;
    wire [PORT_SEL_WIDTH-1:0] req_port_sel;
    wire [PORT_SEL_WIDTH-1:0] wdata_port_sel;
    wire [PORT_SEL_WIDTH-1:0] rdata_port_sel;

    wire req_fifo_wr_ready [0:AXI_PORT_NUM-1];
    wire wdata_fifo_wr_ready [0:AXI_PORT_NUM-1];
    wire [TXN_DATA_WIDTH-1:0] rdata_fifo [0:AXI_PORT_NUM-1];
    wire rdata_fifo_valid [0:AXI_PORT_NUM-1];

    reg req_wr_en [0:AXI_PORT_NUM-1];
    reg wdata_wr_en [0:AXI_PORT_NUM-1];
    reg rdata_rd [0:AXI_PORT_NUM-1];

    wire req_fire;
    wire wdata_fire;
    wire rdata_fire;

    integer i;
    assign {req_dram_addr, req_type} = req_in;
    assign req_local = {req_dram_addr, burst_len, req_type};
    assign req_port_sel = req_cnt;
    assign wdata_port_sel = wdata_cnt;
    assign rdata_port_sel = rdata_cnt;

    generate
        genvar k;
        for (k = 0; k < AXI_PORT_NUM; k++) begin: per_port_fifos
            fwft_fifo #(
                .DATA_WIDTH(AXI_REQ_WIDTH),
                .DEPTH(2),
                .TYPE("distributed"),
                .TCQ(TCQ)
            ) req_fifo_i (
                .clk(clk),
                .rst_n(rst_n),
                .rdata(req_out[k]),
                .rdata_valid(req_valid_out[k]),
                .rdata_rd(req_rd_out[k]),
                .wdata(req_local),
                .wdata_valid(req_wr_en[k]),
                .wdata_rd(req_fifo_wr_ready[k]),
                .current_depth()
            );

            fwft_fifo #(
                .DATA_WIDTH(TXN_DATA_WIDTH),
                .DEPTH(2),
                .TYPE("distributed"),
                .TCQ(TCQ)
            ) wdata_fifo_i (
                .clk(clk),
                .rst_n(rst_n),
                .rdata(wdata_out[k]),
                .rdata_valid(wdata_valid_out[k]),
                .rdata_rd(wdata_rd_out[k]),
                .wdata(wdata_in),
                .wdata_valid(wdata_wr_en[k]),
                .wdata_rd(wdata_fifo_wr_ready[k]),
                .current_depth()
            );

            fwft_fifo #(
                .DATA_WIDTH(TXN_DATA_WIDTH),
                .DEPTH(2),
                .TYPE("distributed"),
                .TCQ(TCQ)
            ) rdata_fifo_i (
                .clk(clk),
                .rst_n(rst_n),
                .rdata(rdata_fifo[k]),
                .rdata_valid(rdata_fifo_valid[k]),
                .rdata_rd(rdata_rd[k]),
                .wdata(rdata_in[k]),
                .wdata_valid(rdata_valid_in[k]),
                .wdata_rd(rdata_rd_in[k]),
                .current_depth()
            );
        end
    endgenerate

    always @(*) begin
        req_rd_in = 1'b1;
        if (req_valid_in) begin
            req_rd_in = req_fifo_wr_ready[req_port_sel];
        end
    end

    always @(*) begin
        wdata_rd_in = 1'b1;
        if (wdata_valid_in) begin
            wdata_rd_in = wdata_fifo_wr_ready[wdata_port_sel];
        end
    end

    always @(*) begin
        rdata_out = rdata_fifo[rdata_port_sel];
        rdata_valid_out = rdata_fifo_valid[rdata_port_sel];
    end

    always @(*) begin
        for (i = 0; i < AXI_PORT_NUM; i++) begin
            req_wr_en[i] = 1'b0;
            wdata_wr_en[i] = 1'b0;
            rdata_rd[i] = 1'b0;
        end

        if (req_fire) begin
            req_wr_en[req_port_sel] = 1'b1;
        end

        if (wdata_fire) begin
            wdata_wr_en[wdata_port_sel] = 1'b1;
        end

        if (rdata_fire) begin
            rdata_rd[rdata_port_sel] = 1'b1;
        end
    end

    assign req_fire = req_valid_in && req_rd_in;
    assign wdata_fire = wdata_valid_in && wdata_rd_in;
    assign rdata_fire = rdata_valid_out && rdata_rd_out;

    always @(posedge clk) begin
        if (~rst_n) begin
            running <= #TCQ 0;
            req_cnt <= #TCQ {PORT_SEL_WIDTH{1'b0}};
            wdata_cnt <= #TCQ {PORT_SEL_WIDTH{1'b0}};
            rdata_cnt <= #TCQ {PORT_SEL_WIDTH{1'b0}};
        end
        else begin
            running <= #TCQ 1;
            if (req_fire) begin
                if (req_cnt == AXI_PORT_NUM - 1) begin
                    req_cnt <= #TCQ {PORT_SEL_WIDTH{1'b0}};
                end
                else begin
                    req_cnt <= #TCQ req_cnt + 1'b1;
                end
            end

            if (wdata_fire) begin
                if (wdata_cnt == AXI_PORT_NUM - 1) begin
                    wdata_cnt <= #TCQ {PORT_SEL_WIDTH{1'b0}};
                end
                else begin
                    wdata_cnt <= #TCQ wdata_cnt + 1'b1;
                end
            end

            if (rdata_fire) begin
                if (rdata_cnt == AXI_PORT_NUM - 1) begin
                    rdata_cnt <= #TCQ {PORT_SEL_WIDTH{1'b0}};
                end
                else begin
                    rdata_cnt <= #TCQ rdata_cnt + 1'b1;
                end
            end
        end
    end

endmodule
