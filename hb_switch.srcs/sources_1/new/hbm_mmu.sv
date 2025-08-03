`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07/31/2025 02:35:05 PM
// Design Name: 
// Module Name: hbm_mmu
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


module hbm_mmu #(
    parameter CELL_DATA_WIDTH = 2048,
    parameter CELL_HBM_ADDR_WIDTH = 23,
    parameter CELL_WBUFFER_ADDR_WIDTH = 6,
    parameter CELL_PREFETCH_ADDR_WIDTH = 8,
    parameter CELL_RBUFFER_ADDR_WIDTH = 5,
    parameter PD_ID_WIDTH = 20,
    parameter CELL_ID_WIDTH = 64,
    parameter CMD_WIDTH = 1,
    parameter BURST_LENGTH = 4,
    parameter AXI_PORT_NUM = 4,
    parameter AXI_PORT_WIDTH = 4,
    localparam REQ_WIDTH = CELL_HBM_ADDR_WIDTH + CMD_WIDTH + BURST_LENGTH,
    parameter TXN_DATA_WIDTH = 2048,
    localparam INTERLEAVE = 0,
    localparam PARALLEL = 1,
    parameter ADDR_MAP = INTERLEAVE,
    parameter TCQ = 1
)(
    // clock and reset
    input clk,
    input rst_n,
    // cell write in
    input cell_write_en,
    input [CELL_DATA_WIDTH-1:0] cell_write,
    input [CELL_HBM_ADDR_WIDTH-1:0] cell_write_hbm_addr,
    input [PD_ID_WIDTH-1:0] cell_write_pd_id,
    input [AXI_PORT_WIDTH-1:0] cell_write_axi_port, // enabled when used interleaved address map
    output [CELL_WBUFFER_ADDR_WIDTH-1:0] next_wbuffer_addr [0:AXI_PORT_NUM-1],
    output [CELL_WBUFFER_ADDR_WIDTH:0] allocated_wbuffer_cells [0:AXI_PORT_NUM-1],
    // cell read out
    output reg cell_read_valid,
    output reg [CELL_DATA_WIDTH-1:0] cell_read,
    output reg [CELL_PREFETCH_ADDR_WIDTH-1:0] cell_read_prefetch_addr_out,
    output reg [CELL_ID_WIDTH-1:0] cell_read_id_out,
    input cell_read_rd,
    // cell read req
    input cell_read_en,
    input [CELL_HBM_ADDR_WIDTH-1:0] cell_read_hbm_addr,
    input [PD_ID_WIDTH-1:0] cell_read_pd_id,
    input [CELL_PREFETCH_ADDR_WIDTH-1:0] cell_read_prefetch_addr_in,
    input [CELL_ID_WIDTH-1:0] cell_read_id_in,
    input [CELL_WBUFFER_ADDR_WIDTH-1:0] cell_read_wbuffer_addr,
    input [AXI_PORT_WIDTH-1:0] cell_read_axi_port, // enabled when used interleaved address map
    // req out
    output [REQ_WIDTH-1:0] req_out [0:AXI_PORT_NUM-1],
    output req_out_valid [0:AXI_PORT_NUM-1],
    input req_out_rd [0:AXI_PORT_NUM-1],
    // data write to dram
    output [TXN_DATA_WIDTH-1:0] wdata_out [0:AXI_PORT_NUM-1],
    output wdata_out_valid [0:AXI_PORT_NUM-1],
    input wdata_out_rd [0:AXI_PORT_NUM-1],
    // data read from dram
    input [TXN_DATA_WIDTH-1:0] rdata_in [0:AXI_PORT_NUM-1],
    input rdata_in_valid [0:AXI_PORT_NUM-1],
    output rdata_in_rd [0:AXI_PORT_NUM-1]
    );

    reg cell_write_en_per_axi_port [0:AXI_PORT_NUM-1];
    reg [TXN_DATA_WIDTH-1:0] cell_write_per_axi_port [0:AXI_PORT_NUM-1];
    reg [PD_ID_WIDTH-1:0] cell_write_pd_id_per_axi_port [0:AXI_PORT_NUM-1];
    reg [CELL_HBM_ADDR_WIDTH-1:0] cell_write_hbm_addr_per_axi_port [0:AXI_PORT_NUM-1];

    reg cell_read_en_per_axi_port [0:AXI_PORT_NUM-1];
    reg [CELL_ID_WIDTH-1:0] cell_read_id_in_per_axi_port [0:AXI_PORT_NUM-1];
    reg [CELL_PREFETCH_ADDR_WIDTH-1:0] cell_read_prefetch_addr_in_per_axi_port [0:AXI_PORT_NUM-1];
    reg [CELL_WBUFFER_ADDR_WIDTH-1:0] cell_read_wbuffer_addr_per_axi_port [0:AXI_PORT_NUM-1];
    reg [PD_ID_WIDTH-1:0] cell_read_pd_id_per_axi_port [0:AXI_PORT_NUM-1];
    reg [CELL_HBM_ADDR_WIDTH-1:0] cell_read_hbm_addr_per_axi_port [0:AXI_PORT_NUM-1];

    wire [TXN_DATA_WIDTH-1:0] cell_read_to_switch_per_axi_port [0:AXI_PORT_NUM-1];
    wire [CELL_ID_WIDTH-1:0] cell_read_id_out_per_axi_port [0:AXI_PORT_NUM-1];
    wire [CELL_PREFETCH_ADDR_WIDTH-1:0] cell_read_prefetch_addr_out_per_axi_port [0:AXI_PORT_NUM-1];
    wire cell_read_valid_out_per_axi_port [0:AXI_PORT_NUM-1];
    reg cell_read_to_switch_rd_per_axi_port [0:AXI_PORT_NUM-1];

    reg cell_valid_from_all_axi_ports; // used in parallel address map

    integer i;
    always @(*) begin
        if (ADDR_MAP == INTERLEAVE) begin
            cell_write_en_per_axi_port[cell_write_axi_port] = cell_write_en;
            cell_write_per_axi_port[cell_write_axi_port] = cell_write;
            cell_write_pd_id_per_axi_port[cell_write_axi_port] = cell_write_pd_id;
            cell_write_hbm_addr_per_axi_port[cell_write_axi_port] = cell_write_hbm_addr;

            cell_read_en_per_axi_port[cell_read_axi_port] = cell_read_en;
            cell_read_pd_id_per_axi_port[cell_read_axi_port] = cell_read_pd_id;
            cell_read_hbm_addr_per_axi_port[cell_read_axi_port] = cell_read_hbm_addr;
            cell_read_prefetch_addr_in_per_axi_port[cell_read_axi_port] = cell_read_prefetch_addr_in;
            cell_read_id_in_per_axi_port[cell_read_axi_port] = cell_read_id_in;
            cell_read_wbuffer_addr_per_axi_port[cell_read_axi_port] = cell_read_wbuffer_addr;
        end
        else begin
            for (i = 0; i < AXI_PORT_NUM; i++) begin
                cell_write_en_per_axi_port[i] = cell_write_en;
                cell_write_per_axi_port[i] = cell_write[i*TXN_DATA_WIDTH+:TXN_DATA_WIDTH];
                cell_write_pd_id_per_axi_port[i] = cell_write_pd_id;
                cell_write_hbm_addr_per_axi_port[i] = cell_write_hbm_addr;

                cell_read_en_per_axi_port[i] = cell_read_en;
                cell_read_pd_id_per_axi_port[i] = cell_read_pd_id;
                cell_read_hbm_addr_per_axi_port[i] = cell_read_hbm_addr;
                cell_read_prefetch_addr_in_per_axi_port[i] = cell_read_prefetch_addr_in;
                cell_read_id_in_per_axi_port[i] = cell_read_id_in;
                cell_read_wbuffer_addr_per_axi_port[i] = cell_read_wbuffer_addr;
            end
        end
    end

    genvar j;
    generate
        for (j = 0; j < AXI_PORT_NUM; j++) begin
            hbm_control_unit #(
                .TXN_DATA_WIDTH(TXN_DATA_WIDTH),
                .CELL_WBUFFER_ADDR_WIDTH(CELL_WBUFFER_ADDR_WIDTH),
                .CELL_PREFETCH_ADDR_WIDTH(CELL_PREFETCH_ADDR_WIDTH),
                .CELL_HBM_ADDR_WIDTH(CELL_HBM_ADDR_WIDTH),
                .CELL_RBUFFER_ADDR_WIDTH(CELL_RBUFFER_ADDR_WIDTH),
                .PD_ID_WIDTH(PD_ID_WIDTH),
                .CELL_ID_WIDTH(CELL_ID_WIDTH),
                .CMD_WIDTH(CMD_WIDTH),
                .BURST_LENGTH(BURST_LENGTH),
                .TCQ(TCQ)
            ) hbm_control_unit_i (
                .clk(clk),
                .rst_n(rst_n),
                .cell_write(cell_write_per_axi_port[j]),
                .cell_write_en(cell_write_en_per_axi_port[j]),
                .cell_write_pd_id(cell_write_pd_id_per_axi_port[j]),
                .cell_write_hbm_addr(cell_write_hbm_addr_per_axi_port[j]),
                .next_wbuffer_addr(next_wbuffer_addr[j]),
                .cell_read_en(cell_read_en_per_axi_port[j]),
                .cell_read_id_in(cell_read_id_in_per_axi_port[j]),
                .cell_read_prefetch_addr_in(cell_read_prefetch_addr_in_per_axi_port[j]),
                .cell_read_wbuffer_addr(cell_read_wbuffer_addr_per_axi_port[j]),
                .cell_read_pd_id(cell_read_pd_id_per_axi_port[j]),
                .cell_read_hbm_addr(cell_read_hbm_addr_per_axi_port[j]),
                .cell_read_to_switch(cell_read_to_switch_per_axi_port[j]),
                .cell_read_id_out(cell_read_id_out_per_axi_port[j]),
                .cell_read_prefetch_addr_out(cell_read_prefetch_addr_out_per_axi_port[j]),
                .cell_read_valid_out(cell_read_valid_out_per_axi_port[j]),
                .cell_read_to_switch_rd(cell_read_to_switch_rd_per_axi_port[j]),
                .cell_read_from_dram(rdata_in[j]),
                .cell_read_from_dram_valid(rdata_in_valid[j]),
                .cell_read_from_dram_rd(rdata_in_rd[j]),
                .cell_write_to_dram(wdata_out[j]),
                .cell_write_to_dram_valid(wdata_out_valid[j]),
                .cell_write_to_dram_rd(wdata_out_rd[j]),
                .req_to_dram(req_out[j]),
                .req_to_dram_valid(req_out_valid[j]),
                .req_to_dram_rd(req_out_rd[j])
            );
        end
    endgenerate

    
    always @(*) begin
        if (ADDR_MAP == PARALLEL) begin
            cell_valid_from_all_axi_ports = 1;
            for (i = 0; i < AXI_PORT_NUM; i++) begin
                cell_valid_from_all_axi_ports &= cell_read_valid_out_per_axi_port[i];
                cell_read[i*TXN_DATA_WIDTH+:TXN_DATA_WIDTH] = cell_read_to_switch_per_axi_port[i];
                cell_read_to_switch_rd_per_axi_port[i] = cell_read_rd;
            end
        end
    end

    always @(*) begin
        if (ADDR_MAP == PARALLEL) begin
            if (cell_valid_from_all_axi_ports) begin
                cell_read_valid = 1;
                cell_read_id_out = cell_read_id_out_per_axi_port[0];
                cell_read_prefetch_addr_out = cell_read_prefetch_addr_out_per_axi_port[0];
            end
            else begin
                cell_read_valid = 0;
            end
        end
        else begin
            
        end
    end


endmodule
