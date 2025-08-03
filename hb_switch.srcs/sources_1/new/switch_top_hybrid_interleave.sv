`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 08/01/2025 07:28:46 PM
// Design Name: 
// Module Name: switch_top_hybrid_interleave
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module switch_top_hybrid_interleave #(
    parameter CELL_DATA_WIDTH = 2048,
    parameter PD_WIDTH = 128,
    parameter PORT_WIDTH = 4,
    parameter PORT_NUM = 4,
    parameter PD_NUM_WIDTH = 32,
    parameter CELL_GLOBAL_NUM_WIDTH = 20,
    parameter GLOBAL_PD_ADDR_WIDTH = 18,
    parameter AXI_PORT_NUM = 4,
    parameter ADDR_MAP
)(
    // clock and reset
    input clk,
    input clk_n,
    input HBM_REF_CLK_0, // twice as clk
    // cell input
    input [CELL_DATA_WIDTH-1:0] cell_in,
    input cell_valid_in,
    output cell_rd,
    // PD input
    input [PD_WIDTH-1:0] pd_in,
    input pd_valid_in,
    output pd_rd,
    // cell output
    output cell_valid_out,
    // PD output
    output [PORT_WIDTH-1:0] port_txmit,
    output pd_valid_out,
    // output counters
    output [PD_NUM_WIDTH:0] total_pd,
    output [PD_NUM_WIDTH:0] accepted_pd,
    output [PD_NUM_WIDTH:0] buffered_pd,
    output [PD_NUM_WIDTH:0] dropped_pd,
    output [CELL_GLOBAL_NUM_WIDTH:0] pd_global_queue_len [0:PORT_NUM-1]
    );
 
    localparam INTERLEAVE = 0;
    localparam PARALLEL = 1;

    localparam PREFETCH_PD_ADDR_WIDTH = 4;
    localparam CELL_HBM_ADDR_WIDTH = 23;
    localparam CELL_WBUFFER_ADDR_WIDTH = 6;
    localparam CELL_RBUFFER_ADDR_WIDTH = 5;
    localparam CELL_SRAM_ADDR_WIDTH = 12;
    localparam CELL_PREFETCH_ADDR_WIDTH = 8;
    localparam CELL_ID_WIDTH = 64;
    localparam CELL_NUM_WIDTH = 6;
    localparam PKT_LEN_WIDTH = 14;
    localparam PD_ID_WIDTH = 20;
    localparam AXI_PORT_WIDTH = 4;
    localparam TXN_DATA_WIDTH = (ADDR_MAP == INTERLEAVE) ? CELL_DATA_WIDTH : (CELL_DATA_WIDTH / AXI_PORT_NUM);
    localparam BURST_SIZE = 5;
    localparam STACK_WIDTH = 1;
    localparam CMD_WIDTH = 1;
    localparam BURST_LENGTH = 4;
    localparam MAX_AXI_PORT_NUM = 1 << AXI_PORT_WIDTH;
    localparam REQ_WIDTH = CELL_HBM_ADDR_WIDTH + CMD_WIDTH + BURST_LENGTH;

    // between switch core and mmu
    wire [CELL_DATA_WIDTH-1:0] cell_dram_write;
    wire [CELL_HBM_ADDR_WIDTH-1:0] cell_dram_write_addr;
    wire cell_dram_write_en;
    wire [PORT_WIDTH-1:0] cell_dram_write_port;
    wire [AXI_PORT_WIDTH-1:0] cell_dram_write_axi_port;
    wire [PD_ID_WIDTH-1:0] cell_dram_write_pd_id; 
    wire [CELL_WBUFFER_ADDR_WIDTH-1:0] next_wbuffer_addr [0:AXI_PORT_NUM-1];

    wire [CELL_DATA_WIDTH-1:0] cell_dram_read;
    wire [CELL_WBUFFER_ADDR_WIDTH-1:0] cell_dram_prefetch_addr;
    wire [CELL_ID_WIDTH-1:0] cell_dram_id;
    wire [PORT_WIDTH-1:0] cell_dram_read_port;
    wire cell_dram_valid;
    wire cell_dram_rd;
    
    wire [CELL_HBM_ADDR_WIDTH-1:0] cell_read_dram_addr;
    wire cell_read_dram_valid;
    wire [CELL_WBUFFER_ADDR_WIDTH-1:0] cell_read_wbuffer_addr;
    wire [PD_ID_WIDTH-1:0] cell_read_dram_pd_id;
    wire [CELL_ID_WIDTH-1:0] cell_read_dram_id;
    wire [PORT_WIDTH-1:0] cell_read_dram_port;
    wire [AXI_PORT_WIDTH-1:0] cell_read_dram_axi_port;
    wire cell_read_dram_rd;

    // between mmu and hbm interface
    wire [TXN_DATA_WIDTH-1:0] wdata [0:AXI_PORT_NUM-1];
    wire wdata_valid [0:AXI_PORT_NUM-1];
    wire wdata_rdy [0:AXI_PORT_NUM-1];

    wire [TXN_DATA_WIDTH-1:0] rdata [0:AXI_PORT_NUM-1];
    wire rdata_valid [0:AXI_PORT_NUM-1];
    wire rdata_rdy [0:AXI_PORT_NUM-1];
 
    wire [REQ_WIDTH-1:0] req;
    wire req_valid;
    wire req_rdy;

    switch_core #(
        .PD_WIDTH(PD_WIDTH),
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .CELL_SRAM_ADDR_WIDTH(CELL_SRAM_ADDR_WIDTH),
        .CELL_PREFETCH_ADDR_WIDTH(CELL_PREFETCH_ADDR_WIDTH),
        .CELL_ID_WIDTH(CELL_ID_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .PKT_LEN_WIDTH(PKT_LEN_WIDTH),
        .PORT_NUM(PORT_NUM),
        .PD_ID_WIDTH(PD_ID_WIDTH),
        .PD_NUM_WIDTH(PD_NUM_WIDTH),
        .GLOBAL_PD_ADDR_WIDTH(GLOBAL_PD_ADDR_WIDTH),
        .PREFETCH_PD_ADDR_WIDTH(PREFETCH_PD_ADDR_WIDTH)
    ) switch_core_i (
        .clk(clk),
        .rst_n(rst_n),
        .pd_in(pd_in),
        .pd_valid_in(pd_valid_in),
        .pd_rd(pd_rd),
        .pd_valid_out(pd_valid_out),
        .port_txmit(port_txmit),
        .cell_in(cell_in),
        .cell_valid_in(cell_valid_in),
        .cell_rd(cell_rd),
        .cell_valid_out(cell_valid_out),
        .cell_dram_write(cell_dram_write),
        .cell_dram_write_addr(cell_dram_write_addr),
        .cell_dram_write_en(cell_dram_write_en),
        .cell_dram_write_port(cell_dram_write_port),
        .cell_dram_write_pd_id(cell_dram_write_pd_id),
        .cell_dram_write_axi_port(cell_dram_write_axi_port),
        .next_wbuffer_addr(next_wbuffer_addr),
        .cell_dram_read(cell_dram_read),
        .cell_dram_prefetch_addr(cell_dram_prefetch_addr),
        .cell_dram_id(cell_dram_id),
        .cell_dram_read_port(cell_dram_read_port),
        .cell_dram_valid(cell_dram_valid),
        .cell_dram_rd(cell_dram_rd),
        .cell_read_dram_addr(cell_read_dram_addr),
        .cell_read_dram_valid(cell_read_dram_valid),
        .cell_read_wbuffer_addr(cell_read_wbuffer_addr),
        .cell_read_dram_pd_id(cell_read_dram_pd_id),
        .cell_read_dram_id(cell_read_dram_id),
        .cell_read_dram_port(cell_read_dram_port),
        .cell_read_dram_axi_port(cell_read_dram_axi_port),
        .cell_read_dram_rd(cell_read_dram_rd),
        .pd_global_queue_len(pd_global_queue_len),
        .total_pd(total_pd),
        .accepted_pd(accepted_pd),
        .dropped_pd(dropped_pd),
        .buffered_pd(buffered_pd)
    );

    hbm_mmu #(
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .CELL_HBM_ADDR_WIDTH(CELL_HBM_ADDR_WIDTH),
        .CELL_WBUFFER_ADDR_WIDTH(CELL_WBUFFER_ADDR_WIDTH),
        .CELL_PREFETCH_ADDR_WIDTH(CELL_PREFETCH_ADDR_WIDTH),
        .CELL_RBUFFER_ADDR_WIDTH(CELL_RBUFFER_ADDR_WIDTH),
        .PD_ID_WIDTH(PD_ID_WIDTH),
        .CELL_ID_WIDTH(CELL_ID_WIDTH),
        .CMD_WIDTH(CMD_WIDTH),
        .BURST_LENGTH(BURST_LENGTH),
        .AXI_PORT_NUM(AXI_PORT_NUM),
        .AXI_PORT_WIDTH(AXI_PORT_WIDTH),
        .TXN_DATA_WIDTH(TXN_DATA_WIDTH),
        .ADDR_MAP(ADDR_MAP)
    ) hbm_mmu_i (
        .clk(clk),
        .rst_n(rst_n),
        .cell_write_en(cell_dram_write_en),
        .cell_write(cell_dram_write),
        .cell_write_hbm_addr(cell_dram_write_addr),
        .cell_write_pd_id(cell_dram_write_pd_id),
        .cell_write_axi_port(cell_dram_write_axi_port),
        .next_wbuffer_addr(next_wbuffer_addr),
        .allocated_wbuffer_cells(allocated_wbuffer_cells),
        .cell_read_valid(cell_dram_valid),
        .cell_read(cell_dram_read),
        .cell_read_prefetch_addr(cell_dram_prefetch_addr),
        .cell_read_id_out(cell_dram_id),
        .cell_read_rd(cell_dram_rd),
        .cell_read_en(cell_read_dram_valid),
        .cell_read_hbm_addr(cell_read_dram_addr),
        .cell_read_pd_id(cell_read_dram_pd_id),
        .cell_read_prefetch_addr_in(cell_read_prefetch_addr),
        .cell_read_id_in(cell_read_dram_id),
        .cell_read_wbuffer_addr(cell_read_wbuffer_addr),
        .cell_read_axi_port(cell_read_dram_axi_port),
        .req_out(req),
        .req_out_valid(req_valid),
        .req_out_rd(req_rdy),
        .wdata_out(wdata),
        .wdata_out_valid(wdata_valid),
        .wdata_out_rd(wdata_rdy),
        .rdata_in(rdata_in),
        .rdata_in_valid(rdata_valid),
        .rdata_in_rd(rdata_rdy)
    );

    hbm_interface #(
        .TXN_DATA_WIDTH(TXN_DATA_WIDTH),
        .ADDR_WIDTH_PER_AXI_PORT(CELL_HBM_ADDR_WIDTH),
        .CMD_WIDTH(CMD_WIDTH),
        .BURST_SIZE(BURST_SIZE),
        .BURST_LENGTH(BURST_LENGTH),
        .AXI_PORT_NUM(AXI_PORT_NUM),
        .MAX_AXI_PORT_NUM(MAX_AXI_PORT_NUM),
        .AXI_PORT_WIDTH(AXI_PORT_WIDTH),
        .STACK_WIDTH(STACK_WIDTH)
    ) hbm_interface_i (
        .HBM_REF_CLK_0(HBM_REF_CLK_0),
        .clk(clk),
        .rst_n(rst_n),
        .req_in(req),
        .req_valid(req_valid),
        .req_rdy(req_rdy),
        .wdata_in(wdata),
        .wdata_valid(wdata_valid),
        .wdata_rdy(wdata_rdy),
        .rdata_out(rdata),
        .rdata_valid(rdata_valid),
        .rdata_rdy(rdata_rdy)
    );

endmodule
