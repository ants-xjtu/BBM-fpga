`timescale 1ns / 1ps

module hbm_mmu_tb(

    );

    parameter CELL_DATA_WIDTH = 2048;
    parameter CELL_HBM_ADDR_WIDTH = 23;
    parameter CELL_WBUFFER_ADDR_WIDTH = 6;
    parameter CELL_PREFETCH_ADDR_WIDTH = 8;
    parameter CELL_RBUFFER_ADDR_WIDTH = 5;
    parameter PD_ID_WIDTH = 18;
    parameter CELL_ID_WIDTH = 64;
    parameter CMD_WIDTH = 1;
    parameter BURST_LENGTH = 4;
    parameter AXI_PORT_NUM = 4;
    parameter AXI_PORT_WIDTH = 4;
    parameter TXN_DATA_WIDTH = 2048;
    parameter HBM_DATA_WIDTH = 256;
    localparam READ_META_WIDTH = CELL_PREFETCH_ADDR_WIDTH + CELL_ID_WIDTH;
    localparam REQ_WIDTH = CELL_HBM_ADDR_WIDTH + CMD_WIDTH + BURST_LENGTH;
    localparam INTERLEAVE = 0;
    localparam PARALLEL = 1;
    parameter ADDR_MAP = INTERLEAVE;
    parameter TCQ = 1;

    reg clk;
    reg rst_n;

    reg cell_write_en;
    reg [CELL_DATA_WIDTH-1:0] cell_write;
    reg [CELL_HBM_ADDR_WIDTH-1:0] cell_write_hbm_addr;
    reg [PD_ID_WIDTH-1:0] cell_write_pd_id;
    reg [AXI_PORT_WIDTH-1:0] cell_write_axi_port; // enabled when used interleaved address map
    wire [CELL_WBUFFER_ADDR_WIDTH-1:0] next_wbuffer_addr [0:AXI_PORT_NUM-1];
    wire [CELL_WBUFFER_ADDR_WIDTH:0] allocated_wbuffer_cells [0:AXI_PORT_NUM-1];

    wire cell_read_valid;
    wire [CELL_DATA_WIDTH-1:0] cell_read;
    wire read_meta_out;
    reg cell_read_rd;

    reg cell_read_en;
    reg [CELL_HBM_ADDR_WIDTH-1:0] cell_read_hbm_addr;
    reg [PD_ID_WIDTH-1:0] cell_read_pd_id;
    reg [CELL_PREFETCH_ADDR_WIDTH-1:0] cell_read_prefetch_addr;
    reg [CELL_ID_WIDTH-1:0] cell_read_id;
    reg [CELL_WBUFFER_ADDR_WIDTH-1:0] cell_read_wbuffer_addr;
    reg [AXI_PORT_WIDTH-1:0] cell_read_axi_port;

    wire [REQ_WIDTH-1:0] req_out [0:AXI_PORT_NUM-1];
    wire req_out_valid [0:AXI_PORT_NUM-1];
    reg req_out_rd [0:AXI_PORT_NUM-1];

    wire [TXN_DATA_WIDTH-1:0] wdata_out [0:AXI_PORT_NUM-1];
    wire wdata_out_valid [0:AXI_PORT_NUM-1];
    reg wdata_out_rd [0:AXI_PORT_NUM-1];

    reg [TXN_DATA_WIDTH-1:0] rdata_in [0:AXI_PORT_NUM-1];
    reg rdata_in_valid [0:AXI_PORT_NUM-1];
    wire rdata_in_rd [0:AXI_PORT_NUM-1];

    hbm_mmu #(
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .CELL_HBM_ADDR_WIDTH(CELL_HBM_ADDR_WIDTH),
        .CELL_WBUFFER_ADDR_WIDTH(CELL_WBUFFER_ADDR_WIDTH),
        .CELL_PREFETCH_ADDR_WIDTH(CELL_PREFETCH_ADDR_WIDTH),
        .CELL_RBUFFER_ADDR_WIDTH(CELL_RBUFFER_ADDR_WIDTH),
        .PD_ID_WIDTH(PD_ID_WIDTH),
        .CELL_ID_WIDTH(CELL_ID_WIDTH),
        .BURST_LENGTH(BURST_LENGTH),
        .AXI_PORT_NUM(AXI_PORT_NUM),
        .AXI_PORT_WIDTH(AXI_PORT_WIDTH),
        .TXN_DATA_WIDTH(TXN_DATA_WIDTH),
        .HBM_DATA_WIDTH(HBM_DATA_WIDTH),
        .ADDR_MAP(ADDR_MAP),
        .TCQ(TCQ)
    ) UUT (
        .clk(clk),
        .rst_n(rst_n),
        .cell_write_en(cell_write_en),
        .cell_write(cell_write),
        .cell_write_hbm_addr(cell_write_hbm_addr),
        .cell_write_pd_id(cell_write_pd_id),
        .cell_write_axi_port(cell_write_axi_port),
        .next_wbuffer_addr(next_wbuffer_addr),
        .allocated_wbuffer_cells(allocated_wbuffer_cells),
        .cell_read_valid(cell_read_valid),
        .cell_read(cell_read),
        .read_meta_out(read_meta_out),
        .cell_read_rd(cell_read_rd),
        .cell_read_en(cell_read_en),
        .cell_read_hbm_addr(cell_read_hbm_addr),
        .cell_read_pd_id(cell_read_pd_id),
        .cell_read_prefetch_addr(cell_read_prefetch_addr),
        .cell_read_id(cell_read_id),
        .cell_read_wbuffer_addr(cell_read_wbuffer_addr),
        .cell_read_axi_port(cell_read_axi_port),
        .req_out(req_out),
        .req_out_valid(req_out_valid),
        .req_out_rd(req_out_rd),
        .wdata_out(wdata_out),
        .wdata_out_valid(wdata_out_valid),
        .wdata_out_rd(wdata_out_rd),
        .rdata_in(rdata_in),
        .rdata_in_valid(rdata_in_valid),
        .rdata_in_rd(rdata_in_rd)
    );

    always begin
        clk = 1;
        #5;
        clk = 0;
        #5;
    end

    initial begin
        $dumpfile("hbm_mmu_tb.vcd");
        $dumpvars(0, hbm_mmu_tb);
    end

    integer i;
    initial begin
        rst_n = 0;
        for (i = 0; i < AXI_PORT_NUM; i++) begin
            rdata_in_valid[i] = 0;
            wdata_out_rd[i] = 0;
            req_out_rd[i] = 0;
        end
        cell_write_en = 0;
        cell_read_en = 0;
        cell_read_rd = 0;

        #11
        rst_n = 1;
        for (i = 0; i < AXI_PORT_NUM; i++) begin
            rdata_in_valid[i] = 1;
            wdata_out_rd[i] = 1;
            req_out_rd[i] = 1;
        end
        cell_write_en = 1;
        cell_read_en = 1;
        cell_read_rd = 1;
        
        $finish;
    end

endmodule
