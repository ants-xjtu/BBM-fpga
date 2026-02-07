`timescale 1ns / 1ps

module dram_enqueue #(
    parameter CELL_DATA_WIDTH = 4096,
    parameter PORT_WIDTH = 3,
    parameter CELL_NUM_WIDTH = 5,
    parameter DRAM_BUCKET_ADDR_WIDTH = 18,
    parameter HBM_ADDR_WIDTH_PER_AXI_PORT = 23,
    parameter WBUFFER_ADDR_WIDTH = 6,
    parameter PACKED_CELL_NUM = 30,
    localparam PD_META_WIDTH = PORT_WIDTH + CELL_NUM_WIDTH + DRAM_BUCKET_ADDR_WIDTH,
    parameter TCQ = 1,
    parameter RANK_WIDTH = 16
) (
    // clock and reset
    input clk,
    input rst_n,
    // cell in
    input dram_write_en,
    input [CELL_DATA_WIDTH-1:0] cell_sram_to_dram,
    input [PORT_WIDTH-1:0] cell_sram_to_dram_port,
    // dram bucket addr alloc
    input [DRAM_BUCKET_ADDR_WIDTH-1:0] next_dram_bucket_addr,
    output alloc_dram_bucket,
    // data to wbuffer
    output reg [CELL_DATA_WIDTH-1:0] cell_write_out = 0, // do not need reset
    output reg wr_en, // need reset
    output [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] wr_dram_addr,
    // dram enqueue
    input dram_enqueue_in,
    output dram_enqueue,
    output [PORT_WIDTH-1:0] dram_enqueue_port,
    output [CELL_NUM_WIDTH-1:0] dram_enqueue_cell_num,
    output [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_enqueue_bucket,
    // start signal
    output reg running, // need reset
    input [RANK_WIDTH-1:0] current_rank,
    output [RANK_WIDTH-1:0] next_rank
);

    // internal reg
    // need reset
    reg [CELL_NUM_WIDTH-1:0] cnt;
    reg idle;
    reg dram_enqueue_valid;
    // do not need reset
    reg [DRAM_BUCKET_ADDR_WIDTH-1:0] next_dram_bucket_addr_reg = 0;
    reg [PORT_WIDTH-1:0] dram_enqueue_port_reg = 0;

    wire [CELL_NUM_WIDTH-1:0] dram_cell_num = PACKED_CELL_NUM;

    wire pd_meta_valid;
    wire pd_meta_rd;

    always @(posedge clk) begin
        if (~rst_n) begin
            running <= #TCQ 0;
        end
        else begin
            running <= #TCQ 1;
        end
    end

    assign wr_dram_addr = {next_dram_bucket_addr_reg, cnt, 1'b0};

    assign alloc_dram_bucket = (cnt == 0) && wr_en;

    assign dram_enqueue = dram_enqueue_valid & pd_meta_valid;
    assign pd_meta_rd = dram_enqueue;

    always @(posedge clk) begin
        if (~rst_n) begin
            dram_enqueue_valid <= #TCQ 0;
        end
        else begin
            dram_enqueue_valid <= #TCQ dram_enqueue_in;
        end
    end

    reg [RANK_WIDTH-1:0] current_rank_reg;

    integer i;
    always @(posedge clk) begin
        if (~rst_n) begin
            wr_en <= #TCQ 0;
            cnt <= #TCQ 0;
            idle <= #TCQ 1;
        end
        else begin
            if (wr_en) begin
                cnt <= #TCQ cnt + 1;
                if (cnt == PACKED_CELL_NUM-1) begin
                    cnt <= #TCQ 0;
                end
            end

            if (dram_write_en) begin
                wr_en <= #TCQ 1;
                if (idle || (~idle && cnt == PACKED_CELL_NUM - 1)) begin
                    current_rank_reg <= current_rank;
                    next_dram_bucket_addr_reg <= #TCQ next_dram_bucket_addr;
                    dram_enqueue_port_reg <= #TCQ cell_sram_to_dram_port; 
                    idle <= #TCQ 0;
                end
                cell_write_out <= #TCQ cell_sram_to_dram;
            end
            else begin
                cnt <= #TCQ 0;
                idle <= #TCQ 1;
                wr_en <= #TCQ 0;
            end
        end
    end

    fwft_fifo #(
        .DATA_WIDTH(PD_META_WIDTH + RANK_WIDTH),
        .DEPTH(16),
        .TYPE("distributed")
    ) pd_enqueue_fifo_i (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // read port
        .rdata({next_rank, dram_enqueue_bucket, dram_enqueue_port, dram_enqueue_cell_num}),
        .rdata_valid(pd_meta_valid),
        .rdata_rd(pd_meta_rd),
        // write port
        .wdata({current_rank_reg, next_dram_bucket_addr_reg, dram_enqueue_port_reg, dram_cell_num}),
        .wdata_valid((cnt == PACKED_CELL_NUM - 1) && wr_en),
        .wdata_rd()
    );

endmodule