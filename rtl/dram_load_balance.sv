`timescale 1ns / 1ps

module dram_load_balance #(
    parameter CELL_DATA_WIDTH = 4096,
    parameter AXI_PORT_NUM = 8,
    parameter CHUNK_DATA_WIDTH = CELL_DATA_WIDTH / AXI_PORT_NUM,
    parameter TXN_DATA_WIDTH = 4096,
    parameter HBM_DATA_WIDTH = 256,
    parameter AXI_PORT_WIDTH = 4,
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
    output [CHUNK_DATA_WIDTH-1:0] wdata_out [0:AXI_PORT_NUM-1],
    output wdata_last_out [0:AXI_PORT_NUM-1],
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
    input [CHUNK_DATA_WIDTH-1:0] rdata_in [0:AXI_PORT_NUM-1],
    input rdata_last_in [0:AXI_PORT_NUM-1],
    input rdata_valid_in [0:AXI_PORT_NUM-1],
    output rdata_rd_in [0:AXI_PORT_NUM-1],
    // start signal
    output reg running
);

    localparam PORT_SEL_WIDTH = (AXI_PORT_NUM <= 1) ? 1 : $clog2(AXI_PORT_NUM);
    localparam CHUNKS_PER_TXN = TXN_DATA_WIDTH / CHUNK_DATA_WIDTH;
    localparam CHUNK_CNT_WIDTH = (CHUNKS_PER_TXN <= 1) ? 1 : $clog2(CHUNKS_PER_TXN);
    localparam CHUNK_FIFO_DEPTH = 32;
    localparam CHUNK_FIFO_CNT_WIDTH = $clog2(CHUNK_FIFO_DEPTH + 1);
    localparam LOCAL_ADDR_LOW_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT - PORT_SEL_WIDTH - 1;

    wire [BURST_LENGTH-1:0] burst_len = (TXN_DATA_WIDTH / HBM_DATA_WIDTH) - 1;
    wire [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] req_encoded_addr;
    wire [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] req_local_addr;
    wire [LOCAL_ADDR_LOW_WIDTH-1:0] req_local_addr_low;
    wire req_type;
    wire [PORT_SEL_WIDTH-1:0] req_port_sel;
    wire [AXI_REQ_WIDTH-1:0] req_local;
    wire req_fire;
    wire wdata_fire;
    wire rdata_fire;

    wire req_fifo_wr_ready [0:AXI_PORT_NUM-1];
    wire [CHUNK_DATA_WIDTH-1:0] wchunk_fifo_rdata [0:AXI_PORT_NUM-1];
    wire wchunk_fifo_rvalid [0:AXI_PORT_NUM-1];
    wire wchunk_fifo_wr_ready [0:AXI_PORT_NUM-1];
    wire [CHUNK_DATA_WIDTH-1:0] rchunk_fifo_rdata [0:AXI_PORT_NUM-1];
    wire rchunk_fifo_rvalid [0:AXI_PORT_NUM-1];
    wire rchunk_fifo_wr_ready [0:AXI_PORT_NUM-1];

    reg req_wr_en [0:AXI_PORT_NUM-1];
    reg wchunk_wr_en [0:AXI_PORT_NUM-1];
    reg rchunk_rd [0:AXI_PORT_NUM-1];

    reg [CHUNK_CNT_WIDTH-1:0] write_chunk_cnt [0:AXI_PORT_NUM-1];
    reg [CHUNK_FIFO_CNT_WIDTH-1:0] write_req_credit [0:AXI_PORT_NUM-1];

    wire wchunk_pop_fire [0:AXI_PORT_NUM-1];
    wire wchunk_pop_last [0:AXI_PORT_NUM-1];
    wire req_write_fire [0:AXI_PORT_NUM-1];

    integer i;

    assign {req_encoded_addr, req_type} = req_in;
    assign req_port_sel = req_encoded_addr[HBM_ADDR_WIDTH_PER_AXI_PORT-1 -: PORT_SEL_WIDTH];
    assign req_local_addr_low = req_encoded_addr[LOCAL_ADDR_LOW_WIDTH-1:0];
    assign req_local_addr = {{(PORT_SEL_WIDTH + 1){1'b0}}, req_local_addr_low};
    assign req_local = {req_local_addr, burst_len, req_type};

    assign req_fire = req_valid_in && req_rd_in;
    assign wdata_fire = wdata_valid_in && wdata_rd_in;
    assign rdata_fire = rdata_valid_out && rdata_rd_out;

    generate
        genvar k;
        for (k = 0; k < AXI_PORT_NUM; k++) begin: per_port_fifos
            fwft_fifo #(
                .DATA_WIDTH(AXI_REQ_WIDTH),
                .DEPTH(8),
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
                .DATA_WIDTH(CHUNK_DATA_WIDTH),
                .DEPTH(CHUNK_FIFO_DEPTH),
                .TYPE("block"),
                .TCQ(TCQ)
            ) wchunk_fifo_i (
                .clk(clk),
                .rst_n(rst_n),
                .rdata(wchunk_fifo_rdata[k]),
                .rdata_valid(wchunk_fifo_rvalid[k]),
                .rdata_rd(wchunk_pop_fire[k]),
                .wdata(wdata_in[k*CHUNK_DATA_WIDTH +: CHUNK_DATA_WIDTH]),
                .wdata_valid(wchunk_wr_en[k]),
                .wdata_rd(wchunk_fifo_wr_ready[k]),
                .current_depth()
            );

            fwft_fifo #(
                .DATA_WIDTH(CHUNK_DATA_WIDTH),
                .DEPTH(CHUNK_FIFO_DEPTH),
                .TYPE("block"),
                .TCQ(TCQ)
            ) rchunk_fifo_i (
                .clk(clk),
                .rst_n(rst_n),
                .rdata(rchunk_fifo_rdata[k]),
                .rdata_valid(rchunk_fifo_rvalid[k]),
                .rdata_rd(rchunk_rd[k]),
                .wdata(rdata_in[k]),
                .wdata_valid(rdata_valid_in[k]),
                .wdata_rd(rchunk_fifo_wr_ready[k]),
                .current_depth()
            );

            assign req_write_fire[k] = req_valid_out[k] && req_rd_out[k] && req_out[k][0];
            assign wdata_out[k] = wchunk_fifo_rdata[k];
            assign wdata_valid_out[k] = wchunk_fifo_rvalid[k] && (write_req_credit[k] != 0);
            assign wdata_last_out[k] = wdata_valid_out[k] && (write_chunk_cnt[k] == CHUNKS_PER_TXN - 1);
            assign wchunk_pop_fire[k] = wdata_valid_out[k] && wdata_rd_out[k];
            assign wchunk_pop_last[k] = wchunk_pop_fire[k] && (write_chunk_cnt[k] == CHUNKS_PER_TXN - 1);
            assign rdata_rd_in[k] = rchunk_fifo_wr_ready[k];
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
        for (i = 0; i < AXI_PORT_NUM; i = i + 1) begin
            wdata_rd_in = wdata_rd_in & wchunk_fifo_wr_ready[i];
        end
    end

    always @(*) begin
        rdata_out = {CELL_DATA_WIDTH{1'b0}};
        rdata_valid_out = 1'b1;

        for (i = 0; i < AXI_PORT_NUM; i = i + 1) begin
            rdata_out[i*CHUNK_DATA_WIDTH +: CHUNK_DATA_WIDTH] = rchunk_fifo_rdata[i];
            rdata_valid_out = rdata_valid_out & rchunk_fifo_rvalid[i];
        end
    end

    always @(*) begin
        for (i = 0; i < AXI_PORT_NUM; i = i + 1) begin
            req_wr_en[i] = 1'b0;
            wchunk_wr_en[i] = 1'b0;
            rchunk_rd[i] = 1'b0;
        end

        if (req_fire) begin
            req_wr_en[req_port_sel] = 1'b1;
        end

        if (wdata_fire) begin
            for (i = 0; i < AXI_PORT_NUM; i = i + 1) begin
                wchunk_wr_en[i] = 1'b1;
            end
        end

        if (rdata_fire) begin
            for (i = 0; i < AXI_PORT_NUM; i = i + 1) begin
                rchunk_rd[i] = 1'b1;
            end
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            running <= #TCQ 1'b0;
            for (i = 0; i < AXI_PORT_NUM; i = i + 1) begin
                write_chunk_cnt[i] <= #TCQ {CHUNK_CNT_WIDTH{1'b0}};
                write_req_credit[i] <= #TCQ {CHUNK_FIFO_CNT_WIDTH{1'b0}};
            end
        end
        else begin
            running <= #TCQ 1'b1;

            for (i = 0; i < AXI_PORT_NUM; i = i + 1) begin
                case ({req_write_fire[i], wchunk_pop_last[i]})
                    2'b10: write_req_credit[i] <= #TCQ write_req_credit[i] + 1'b1;
                    2'b01: write_req_credit[i] <= #TCQ write_req_credit[i] - 1'b1;
                    default: write_req_credit[i] <= #TCQ write_req_credit[i];
                endcase

                if (wchunk_pop_fire[i]) begin
                    if (write_chunk_cnt[i] == CHUNKS_PER_TXN - 1) begin
                        write_chunk_cnt[i] <= #TCQ {CHUNK_CNT_WIDTH{1'b0}};
                    end
                    else begin
                        write_chunk_cnt[i] <= #TCQ write_chunk_cnt[i] + 1'b1;
                    end
                end
            end
        end
    end

endmodule
