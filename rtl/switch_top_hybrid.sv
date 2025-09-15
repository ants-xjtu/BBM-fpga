`timescale 1ns / 1ps

module switch_top_hybrid #(
    parameter PD_WIDTH = 40,
    parameter CELL_DATA_WIDTH = 4096,
    parameter SRAM_ADDR_WIDTH = 12,
    parameter CELL_NUM_WIDTH = 5,
    parameter PORT_NUM = 16,
    parameter PORT_WIDTH = 4,
    parameter PD_NUM_WIDTH = 64,
    parameter AXI_PORT_NUM = 8,
    parameter AXI_PORT_WIDTH = 4,
    parameter MAX_AXI_PORT_NUM = 16,
    parameter STACK_WIDTH = 1,
    parameter DRAM_BUCKET_ADDR_WIDTH = 16,
    parameter TXN_DATA_WIDTH = 512,
    parameter WBUFFER_ADDR_WIDTH = 8,
    parameter HBM_ADDR_WIDTH_PER_AXI_PORT = 23,
    parameter REQ_TYPE_WIDTH = 1,
    parameter BURST_SIZE = 5,
    parameter BURST_LENGTH = 4,
    parameter PREFETCH_ADDR_WIDTH = 10,
    parameter CELL_ID_WIDTH = 64,
    parameter HBM_DATA_WIDTH = 256,
    parameter SRAM_READ_REQ_FIFO_DEPTH = 32,
    parameter RBUFFER_FIFO_DEPTH = 32,
    parameter DRAM_READ_REQ_FIFO_DEPTH = 256,
    parameter DRAM_WRITE_REQ_FIFO_DEPTH = 256,
    parameter WBUFFER_READ_REQ_FIFO_DEPTH = 256,
    parameter DRAM_VOQ_FIFO_DEPTH = 65536,
    parameter SRAM_VOQ_FIFO_DEPTH = 2048,
    parameter PORT_TX_FIFO_DEPTH = 64,
    parameter READ_DATA_FIFO_DEPTH = 32,
    parameter PACKED_CELL_NUM = 30,
    parameter CONGEST_HIGH_TH = 3072,
    parameter CONGEST_LOW_TH = 512,
    parameter string PORT_RATE = "100G"
)(
    // clock and reset
    input HBM_REF_CLK_0,
    input APB_0_PCLK,
    input APB_0_PRESET_N,
    input clk,
    input rst_n,
    // pkt in
    input [CELL_DATA_WIDTH-1:0] cell_in,
    input cell_valid_in,
    output cell_rd,
    input [PORT_WIDTH-1:0] port_in,
    input [CELL_NUM_WIDTH-1:0] cell_num_in,
    input pkt_valid,
    output next_pkt,
    // pkt out
    output pd_tx,
    output [PORT_WIDTH-1:0] port_tx,
    output cell_tx,
    // congestion manager
    output [PD_NUM_WIDTH-1:0] total_pd,
    output [PD_NUM_WIDTH-1:0] accepted_pd,
    output [PD_NUM_WIDTH-1:0] dropped_pd,
    output [PD_NUM_WIDTH-1:0] sram_buffered_pd,
    output [PD_NUM_WIDTH-1:0] dram_buffered_pd,
    output [SRAM_ADDR_WIDTH:0] free_sram_cells,
    output [DRAM_BUCKET_ADDR_WIDTH:0] free_dram_buckets,
    output [SRAM_ADDR_WIDTH:0] sram_voq_len [0:PORT_NUM-1],
    output sram_voq_enter_congest_state [0:PORT_NUM-1],
    output sram_voq_remove_congest_state [0:PORT_NUM-1],
    output [1:0] sram_voq_state [0:PORT_NUM-1],
    // credit reg
    output [PREFETCH_ADDR_WIDTH:0] port_tx_credit [0:PORT_NUM-1],
    output [WBUFFER_ADDR_WIDTH:0] sram_to_dram_credit,
    output [$clog2(SRAM_READ_REQ_FIFO_DEPTH):0] sram_read_to_tx_credit,
    output [$clog2(SRAM_READ_REQ_FIFO_DEPTH):0] sram_read_to_dram_credit,
    output [$clog2(DRAM_READ_REQ_FIFO_DEPTH):0] dram_read_to_tx_credit,
    output [$clog2(DRAM_VOQ_FIFO_DEPTH):0] dram_voq_balance [0:PORT_NUM-1],
    output [$clog2(SRAM_VOQ_FIFO_DEPTH):0] sram_voq_balance [0:PORT_NUM-1],
    // dram temp
    output DRAM_0_STAT_CATTRIP,
    output [6:0] DRAM_0_STAT_TEMP,
    // start signal
    output reg running // need reset
    );

    localparam REQ_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + REQ_TYPE_WIDTH + BURST_LENGTH;

    // reset tree
    // (* keep = "true" *) reg rst_traffic_manager_n = 0;
    // (* keep = "true" *) reg rst_hbm_infc_n = 0;

    // always @(posedge clk) begin
    //     rst_traffic_manager_n <= rst_n;
    //     rst_hbm_infc_n <= rst_n;
    // end

    // interface of dram
    wire [TXN_DATA_WIDTH-1:0] wdata [0:AXI_PORT_NUM-1];
    wire wdata_valid [0:AXI_PORT_NUM-1];
    wire wdata_rd [0:AXI_PORT_NUM-1];
    wire [REQ_WIDTH-1:0] req [0:AXI_PORT_NUM-1];
    wire req_valid [0:AXI_PORT_NUM-1];
    wire req_rd [0:AXI_PORT_NUM-1];
    wire [TXN_DATA_WIDTH-1:0] rdata [0:AXI_PORT_NUM-1];
    wire rdata_valid [0:AXI_PORT_NUM-1];
    wire rdata_rd [0:AXI_PORT_NUM-1];

    wire wresp_valid [0:AXI_PORT_NUM-1];
    wire [5:0] wresp_id [0:AXI_PORT_NUM-1]; 

    // start signal
    wire traffic_manager_running;
    wire hbm_infc_running;

    always @(posedge clk) begin
        if (~rst_n) begin
            running <= 0;
        end
        else begin
            running <= traffic_manager_running &
                hbm_infc_running;
        end
    end

    traffic_manager #(
        .PD_WIDTH(PD_WIDTH),
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .SRAM_ADDR_WIDTH(SRAM_ADDR_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .PORT_NUM(PORT_NUM),
        .PORT_WIDTH(PORT_WIDTH),
        .PD_NUM_WIDTH(PD_NUM_WIDTH),
        .AXI_PORT_NUM(AXI_PORT_NUM),
        .AXI_PORT_WIDTH(AXI_PORT_WIDTH),
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .TXN_DATA_WIDTH(TXN_DATA_WIDTH),
        .WBUFFER_ADDR_WIDTH(WBUFFER_ADDR_WIDTH),
        .HBM_ADDR_WIDTH_PER_AXI_PORT(HBM_ADDR_WIDTH_PER_AXI_PORT),
        .REQ_TYPE_WIDTH(REQ_TYPE_WIDTH),
        .BURST_LENGTH(BURST_LENGTH),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .CELL_ID_WIDTH(CELL_ID_WIDTH),
        .HBM_DATA_WIDTH(HBM_DATA_WIDTH),
        .SRAM_READ_REQ_FIFO_DEPTH(SRAM_READ_REQ_FIFO_DEPTH),
        .RBUFFER_FIFO_DEPTH(RBUFFER_FIFO_DEPTH),
        .DRAM_READ_REQ_FIFO_DEPTH(DRAM_READ_REQ_FIFO_DEPTH),
        .DRAM_WRITE_REQ_FIFO_DEPTH(DRAM_WRITE_REQ_FIFO_DEPTH),
        .WBUFFER_READ_REQ_FIFO_DEPTH(WBUFFER_READ_REQ_FIFO_DEPTH),
        .DRAM_VOQ_FIFO_DEPTH(DRAM_VOQ_FIFO_DEPTH),
        .SRAM_VOQ_FIFO_DEPTH(SRAM_VOQ_FIFO_DEPTH),
        .PORT_TX_FIFO_DEPTH(PORT_TX_FIFO_DEPTH),
        .READ_DATA_FIFO_DEPTH(READ_DATA_FIFO_DEPTH),
        .PACKED_CELL_NUM(PACKED_CELL_NUM),
        .CONGEST_HIGH_TH(CONGEST_HIGH_TH),
        .CONGEST_LOW_TH(CONGEST_LOW_TH),
        .PORT_RATE(PORT_RATE),
        .TCQ(1)
    ) traffic_manager_i (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // pkt in
        .cell_in(cell_in),
        .cell_valid_in(cell_valid_in),
        .cell_rd(cell_rd),
        .port_in(port_in),
        .cell_num_in(cell_num_in),
        .pkt_valid(pkt_valid),
        .next_pkt(next_pkt),
        // pkt out
        .pd_tx(pd_tx),
        .port_tx(port_tx),
        .cell_tx(cell_tx),
        // interface of dram
        .wdata_out(wdata),
        .wdata_valid_out(wdata_valid),
        .wdata_rd_out(wdata_rd),
        .req_out(req),
        .req_valid_out(req_valid),
        .req_rd_out(req_rd),
        .rdata_in(rdata),
        .rdata_valid_in(rdata_valid),
        .rdata_rd_in(rdata_rd),
        // congestion manager
        .total_pd(total_pd),
        .accepted_pd(accepted_pd),
        .dropped_pd(dropped_pd),
        .sram_buffered_pd(sram_buffered_pd),
        .dram_buffered_pd(dram_buffered_pd),
        .free_sram_cells(free_sram_cells),
        .free_dram_buckets(free_dram_buckets),
        .sram_voq_len(sram_voq_len),
        .sram_voq_enter_congest_state(sram_voq_enter_congest_state),
        .sram_voq_remove_congest_state(sram_voq_remove_congest_state),
        .sram_voq_state(sram_voq_state),
        // credit reg
        .port_tx_credit(port_tx_credit),
        .sram_to_dram_credit(sram_to_dram_credit),
        .sram_read_to_tx_credit(sram_read_to_tx_credit),
        .sram_read_to_dram_credit(sram_read_to_dram_credit),
        .dram_read_to_tx_credit(dram_read_to_tx_credit),
        .dram_voq_balance(dram_voq_balance),
        .sram_voq_balance(sram_voq_balance),
        // start signal
        .running(traffic_manager_running)
    );

    hbm_interface #(
        .TXN_DATA_WIDTH(TXN_DATA_WIDTH),
        .HBM_DATA_WIDTH(HBM_DATA_WIDTH),
        .HBM_ADDR_WIDTH_PER_AXI_PORT(HBM_ADDR_WIDTH_PER_AXI_PORT),
        .REQ_TYPE_WIDTH(REQ_TYPE_WIDTH),
        .BURST_SIZE(BURST_SIZE),
        .BURST_LENGTH(BURST_LENGTH),
        .AXI_PORT_NUM(AXI_PORT_NUM),
        .MAX_AXI_PORT_NUM(MAX_AXI_PORT_NUM),
        .AXI_PORT_WIDTH(AXI_PORT_WIDTH),
        .STACK_WIDTH(STACK_WIDTH),
        .TCQ(1)
    ) hbm_interface_i (
        // clock and reset
        .HBM_REF_CLK_0(HBM_REF_CLK_0),
        .APB_0_PCLK(APB_0_PCLK),
        .clk(clk),
        .rst_n(rst_n),
        .APB_0_PRESET_N(APB_0_PRESET_N),
        // port signal
        .req_in(req),
        .req_valid(req_valid),
        .req_rdy(req_rd),
        .wdata_in(wdata),
        .wdata_valid(wdata_valid),
        .wdata_rdy(wdata_rd),
        .rdata_out(rdata),
        .rdata_valid(rdata_valid),
        .rdata_rdy(rdata_rd),
        .wresp_valid(wresp_valid),
        .wresp_id(wresp_id),
        // temp
        .DRAM_0_STAT_CATTRIP(DRAM_0_STAT_CATTRIP),
        .DRAM_0_STAT_TEMP(DRAM_0_STAT_TEMP),
        // start signal
        .running(hbm_infc_running)
    );

endmodule
