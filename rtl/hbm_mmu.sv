`timescale 1ns / 1ps

module hbm_mmu #(
    parameter CELL_DATA_WIDTH = 2048,
    parameter CELL_HBM_ADDR_WIDTH = 23,
    parameter CELL_WBUFFER_ADDR_WIDTH = 6,
    parameter CELL_PREFETCH_ADDR_WIDTH = 8,
    parameter CELL_RBUFFER_ADDR_WIDTH = 5,
    parameter PD_ID_WIDTH = 18,
    parameter CELL_ID_WIDTH = 64,
    parameter REQ_TYPE_WIDTH = 1,
    parameter BURST_LENGTH = 4,
    parameter AXI_PORT_NUM = 4,
    parameter AXI_PORT_WIDTH = 4,
    localparam READ_META_WIDTH = CELL_PREFETCH_ADDR_WIDTH + CELL_ID_WIDTH,
    localparam REQ_WIDTH = CELL_HBM_ADDR_WIDTH + REQ_TYPE_WIDTH + BURST_LENGTH,
    parameter TXN_DATA_WIDTH = 2048,
    parameter HBM_DATA_WIDTH = 256,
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
    output cell_read_valid,
    output [CELL_DATA_WIDTH-1:0] cell_read,
    output [READ_META_WIDTH-1:0] read_meta_out,
    input cell_read_rd,
    // cell read req
    input cell_read_en,
    input [CELL_HBM_ADDR_WIDTH-1:0] cell_read_hbm_addr,
    input [PD_ID_WIDTH-1:0] cell_read_pd_id,
    input [CELL_PREFETCH_ADDR_WIDTH-1:0] cell_read_prefetch_addr,
    input [CELL_ID_WIDTH-1:0] cell_read_id,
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
    wire cell_read_valid_out_per_axi_port [0:AXI_PORT_NUM-1];
    wire [READ_META_WIDTH-1:0] read_meta_per_axi_port [0:AXI_PORT_NUM-1];
    wire cell_read_to_switch_rd_per_axi_port [0:AXI_PORT_NUM-1];

    wire [TXN_DATA_WIDTH-1:0] cell_read_to_switch_ch_0;
    wire cell_read_valid_out_ch_0;
    wire [READ_META_WIDTH-1:0] read_meta_ch_0;
    wire cell_read_to_switch_rd_ch_0;

    wire [TXN_DATA_WIDTH-1:0] cell_read_to_switch_ch_1;
    wire cell_read_valid_out_ch_1;
    wire [READ_META_WIDTH-1:0] read_meta_ch_1;
    wire cell_read_to_switch_rd_ch_1;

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
            cell_read_prefetch_addr_in_per_axi_port[cell_read_axi_port] = cell_read_prefetch_addr;
            cell_read_id_in_per_axi_port[cell_read_axi_port] = cell_read_id;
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
                cell_read_prefetch_addr_in_per_axi_port[i] = cell_read_prefetch_addr;
                cell_read_id_in_per_axi_port[i] = cell_read_id;
                cell_read_wbuffer_addr_per_axi_port[i] = cell_read_wbuffer_addr;
            end
        end
    end

    genvar j;
    generate
        for (j = 0; j < AXI_PORT_NUM; j++) begin
            hbm_control_unit #(
                .TXN_DATA_WIDTH(TXN_DATA_WIDTH),
                .HBM_DATA_WIDTH(HBM_DATA_WIDTH),
                .CELL_WBUFFER_ADDR_WIDTH(CELL_WBUFFER_ADDR_WIDTH),
                .CELL_PREFETCH_ADDR_WIDTH(CELL_PREFETCH_ADDR_WIDTH),
                .CELL_HBM_ADDR_WIDTH(CELL_HBM_ADDR_WIDTH),
                .CELL_RBUFFER_ADDR_WIDTH(CELL_RBUFFER_ADDR_WIDTH),
                .PD_ID_WIDTH(PD_ID_WIDTH),
                .CELL_ID_WIDTH(CELL_ID_WIDTH),
                .REQ_TYPE_WIDTH(REQ_TYPE_WIDTH),
                .BURST_LENGTH(BURST_LENGTH),
                .TCQ(TCQ)
            ) hbm_control_unit_i (
                .clk(clk),
                .rst_n(rst_n),
                .wdata_in(cell_write_per_axi_port[j]),
                .wr_en(cell_write_en_per_axi_port[j]),
                .wr_pd_id(cell_write_pd_id_per_axi_port[j]),
                .wr_hbm_addr(cell_write_hbm_addr_per_axi_port[j]),
                .next_wbuffer_addr(next_wbuffer_addr[j]),
                .allocated_wbuffer_cells(allocated_wbuffer_cells[j]),
                .rd_en(cell_read_en_per_axi_port[j]),
                .rd_id(cell_read_id_in_per_axi_port[j]),
                .rd_prefetch_addr(cell_read_prefetch_addr_in_per_axi_port[j]),
                .rd_wbuffer_addr(cell_read_wbuffer_addr_per_axi_port[j]),
                .rd_pd_id(cell_read_pd_id_per_axi_port[j]),
                .rd_hbm_addr(cell_read_hbm_addr_per_axi_port[j]),
                .rdata_out(cell_read_to_switch_per_axi_port[j]),
                .read_meta_out(read_meta_per_axi_port[j]),
                .rdata_out_valid(cell_read_valid_out_per_axi_port[j]),
                .rdata_out_rd(cell_read_to_switch_rd_per_axi_port[j]),
                .rdata_in(rdata_in[j]),
                .rdata_in_valid(rdata_in_valid[j]),
                .rdata_in_rd(rdata_in_rd[j]),
                .wdata_out(wdata_out[j]),
                .wdata_valid(wdata_out_valid[j]),
                .wdata_rd(wdata_out_rd[j]),
                .req_out(req_out[j]),
                .req_valid(req_out_valid[j]),
                .req_rd(req_out_rd[j])
            );
        end
    endgenerate

    
    generate
        if (ADDR_MAP == INTERLEAVE) begin
            cell_arbitrator #(
                .DATA_WIDTH(TXN_DATA_WIDTH),
                .CELL_PREFETCH_ADDR_WIDTH(CELL_PREFETCH_ADDR_WIDTH),
                .CELL_ID_WIDTH(CELL_ID_WIDTH),
                .TCQ(TCQ)
            ) cell_arbitrator_0 (
                .clk(clk),
                .rst_n(rst_n),
                .rdata_in_0(cell_read_to_switch_per_axi_port[0]),
                .read_meta_in_0(read_meta_per_axi_port[0]),
                .rdata_valid_in_0(cell_read_valid_out_per_axi_port[0]),
                .rdata_rd_in_0(cell_read_to_switch_rd_per_axi_port[0]),
                .rdata_in_1(cell_read_to_switch_per_axi_port[1]),
                .read_meta_in_1(read_meta_per_axi_port[1]),
                .rdata_valid_in_1(cell_read_valid_out_per_axi_port[1]),
                .rdata_rd_in_1(cell_read_to_switch_rd_per_axi_port[1]),
                .rdata_out(cell_read_to_switch_ch_0),
                .read_meta_out(read_meta_ch_0),
                .rdata_valid_out(cell_read_valid_out_ch_0),
                .rdata_rd_out(cell_read_to_switch_rd_ch_0)
            );

            cell_arbitrator #(
                .DATA_WIDTH(TXN_DATA_WIDTH),
                .CELL_PREFETCH_ADDR_WIDTH(CELL_PREFETCH_ADDR_WIDTH),
                .CELL_ID_WIDTH(CELL_ID_WIDTH),
                .TCQ(TCQ)
            ) cell_arbitrator_1 (
                .clk(clk),
                .rst_n(rst_n),
                .rdata_in_0(cell_read_to_switch_per_axi_port[2]),
                .read_meta_in_0(read_meta_per_axi_port[2]),
                .rdata_valid_in_0(cell_read_valid_out_per_axi_port[2]),
                .rdata_rd_in_0(cell_read_to_switch_rd_per_axi_port[2]),
                .rdata_in_1(cell_read_to_switch_per_axi_port[3]),
                .read_meta_in_1(read_meta_per_axi_port[3]),
                .rdata_valid_in_1(cell_read_valid_out_per_axi_port[3]),
                .rdata_rd_in_1(cell_read_to_switch_rd_per_axi_port[3]),
                .rdata_out(cell_read_to_switch_ch_1),
                .read_meta_out(read_meta_ch_1),
                .rdata_valid_out(cell_read_valid_out_ch_1),
                .rdata_rd_out(cell_read_to_switch_rd_ch_1)
            );

            cell_arbitrator #(
                .DATA_WIDTH(TXN_DATA_WIDTH),
                .CELL_PREFETCH_ADDR_WIDTH(CELL_PREFETCH_ADDR_WIDTH),
                .CELL_ID_WIDTH(CELL_ID_WIDTH),
                .TCQ(TCQ)
            ) cell_arbitrator_2 (
                .clk(clk),
                .rst_n(rst_n),
                .rdata_in_0(cell_read_to_switch_ch_0),
                .read_meta_in_0(read_meta_ch_0),
                .rdata_valid_in_0(cell_read_valid_out_ch_0),
                .rdata_rd_in_0(cell_read_to_switch_rd_ch_0),
                .rdata_in_1(cell_read_to_switch_ch_0),
                .read_meta_in_1(read_meta_ch_1),
                .rdata_valid_in_1(cell_read_valid_out_ch_1),
                .rdata_rd_in_1(cell_read_to_switch_rd_ch_1),
                .rdata_out(cell_read),
                .read_meta_out(read_meta_out),
                .rdata_valid_out(cell_read_valid),
                .rdata_rd_out(cell_read_rd)
            );
        end
    endgenerate
    

endmodule
