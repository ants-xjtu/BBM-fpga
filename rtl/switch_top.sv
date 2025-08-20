`timescale 1ns / 1ps

module switch_top #(
    parameter CELL_DATA_WIDTH = 2048,
    parameter PD_WIDTH = 128,
    parameter PORT_WIDTH = 4,
    parameter PORT_NUM = 4,
    parameter AXI_PORT_NUM = 4,
    parameter AXI_PORT_WIDTH = 4,
    parameter PD_NUM_WIDTH = 32,
    parameter CELL_GLOBAL_NUM_WIDTH = 12,
    parameter CELL_SRAM_ADDR_WIDTH = 12,
    parameter CELL_PREFETCH_ADDR_WIDTH = 8,
    parameter CELL_WBUFFER_ADDR_WIDTH = 6,
    parameter CELL_HBM_ADDR_WIDTH = 23,
    parameter HBM_BUCKET_ADDR_WIDTH = 20,
    parameter CELL_ID_WIDTH = 64,
    parameter CELL_NUM_WIDTH = 6,
    parameter PKT_LEN_WIDTH = 14,
    parameter PD_ID_WIDTH = 18,
    parameter GLOBAL_PD_FIFO_DEPTH = 1 << 10,
    parameter PREFETCH_PD_FIFO_DEPTH = 1 << 6 - 1,
    parameter SRAM_READ_DATA_FIFO_DEPTH = 1 << 6,
    parameter string BUFFER_TYPE = "SRAM"
)(
    // clock and reset
    input clk,
    input rst_n,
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
    output [CELL_GLOBAL_NUM_WIDTH:0] pd_global_queue_len [0:PORT_NUM-1],
    // start signal
    output start_probe,
    // debug
    output [CELL_SRAM_ADDR_WIDTH:0] d_free_sram_cells,
    output [CELL_NUM_WIDTH-1:0] d_cell_num,
    output d_pd_global_queue_rd_0,
    output d_cell_read_en,
    output [PORT_WIDTH-1:0] d_cell_read_port,
    output d_cell_write_en,
    output [PORT_WIDTH-1:0] d_cell_write_port,
    output d_cell_write_location
    );

    (* keep = "TRUE" *) reg rst_core_n = 0;
    (* keep = "TRUE" *) reg rst_prefetch_n = 0;

    // 复位信号缓冲
    always @(posedge clk) begin
        if (rst_n) begin
            rst_core_n <= 1'b1;
            rst_prefetch_n <= 1'b1;
        end
    end

    generate
        if (BUFFER_TYPE == "SRAM") begin
            // cell write to dram
            reg [CELL_WBUFFER_ADDR_WIDTH:0] free_wbuffer_cells [0:AXI_PORT_WIDTH-1] = '{default: 0};
            wire [CELL_DATA_WIDTH-1:0] cell_dram_write;
            wire [CELL_HBM_ADDR_WIDTH-1:0] cell_dram_write_addr;
            wire cell_dram_write_en;
            wire [PORT_WIDTH-1:0] cell_dram_write_port;
            wire [AXI_PORT_WIDTH-1:0] cell_dram_write_axi_port;
            wire [PD_ID_WIDTH-1:0] cell_dram_write_pd_id;
            reg [CELL_WBUFFER_ADDR_WIDTH-1:0] next_wbuffer_addr [0:AXI_PORT_NUM-1] = '{default: 0};

            // cell read from to dram
            reg [CELL_DATA_WIDTH-1:0] cell_dram_read = 0;
            reg [READ_META_WIDTH-1:0] cell_dram_meta = 0;
            reg [PORT_WIDTH-1:0] cell_dram_read_port = 0;
            reg cell_dram_valid;
            wire cell_dram_rd;

            // cell read request to dram
            wire [CELL_HBM_ADDR_WIDTH-1:0] cell_read_dram_addr;
            wire cell_read_dram_valid;
            wire [CELL_WBUFFER_ADDR_WIDTH-1:0] cell_read_wbuffer_addr;
            wire [PD_ID_WIDTH-1:0] cell_read_dram_pd_id;
            wire [CELL_ID_WIDTH-1:0] cell_read_dram_id;
            wire [PORT_WIDTH-1:0] cell_read_dram_port;
            wire [AXI_PORT_WIDTH-1:0] cell_read_dram_axi_port;
            reg cell_read_dram_rd = 0;
        end
        else begin
            // between switch core and mmu
            // cell write to dram
            wire [CELL_WBUFFER_ADDR_WIDTH:0] free_wbuffer_cells [0:AXI_PORT_WIDTH-1];
            wire [CELL_DATA_WIDTH-1:0] cell_dram_write;
            wire [CELL_HBM_ADDR_WIDTH-1:0] cell_dram_write_addr;
            wire cell_dram_write_en;
            wire [PORT_WIDTH-1:0] cell_dram_write_port;
            wire [AXI_PORT_WIDTH-1:0] cell_dram_write_axi_port;
            wire [PD_ID_WIDTH-1:0] cell_dram_write_pd_id;
            wire [CELL_PREFETCH_ADDR_WIDTH-1:0] cell_read_dram_prefetch_addr;
            wire [CELL_WBUFFER_ADDR_WIDTH-1:0] next_wbuffer_addr [0:AXI_PORT_NUM-1];

            // cell read from to dram
            wire [CELL_DATA_WIDTH-1:0] cell_dram_read;
            wire [READ_META_WIDTH-1:0] cell_dram_meta;
            wire [PORT_WIDTH-1:0] cell_dram_read_port;
            wire cell_dram_valid;
            wire cell_dram_rd;

            // cell read request to dram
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
        end
    endgenerate

    wire d_pd_global_queue_rd [0:PORT_WIDTH-1];
    assign d_pd_global_queue_rd_0 = d_pd_global_queue_rd[0];

    switch_core #(
        .PD_WIDTH(PD_WIDTH),
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .CELL_SRAM_ADDR_WIDTH(CELL_SRAM_ADDR_WIDTH),
        .CELL_PREFETCH_ADDR_WIDTH(CELL_PREFETCH_ADDR_WIDTH),
        .CELL_ID_WIDTH(CELL_ID_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .PKT_LEN_WIDTH(PKT_LEN_WIDTH),
        .CELL_GLOBAL_NUM_WIDTH(CELL_GLOBAL_NUM_WIDTH),
        .PORT_NUM(PORT_NUM),
        .PORT_WIDTH(PORT_WIDTH),
        .PD_ID_WIDTH(PD_ID_WIDTH),
        .PD_NUM_WIDTH(PD_NUM_WIDTH),
        .GLOBAL_PD_FIFO_DEPTH(GLOBAL_PD_FIFO_DEPTH),
        .PREFETCH_PD_FIFO_DEPTH(PREFETCH_PD_FIFO_DEPTH),
        .SRAM_READ_DATA_FIFO_DEPTH(SRAM_READ_DATA_FIFO_DEPTH)
    ) switch_core_i (
        // ready to start signal
        .start_probe(start_probe),
        // clock and reset
        .clk(clk),
        .rst_core_n(rst_core_n),
        .rst_prefetch_n(rst_prefetch_n),
        // PD in
        .pd_in(pd_in),
        .pd_valid_in(pd_valid_in),
        .pd_rd(pd_rd),
        // PD out
        .pd_valid_out(pd_valid_out),
        .port_txmit(port_txmit),
        // cell in
        .cell_in(cell_in),
        .cell_valid_in(cell_valid_in),
        .cell_rd(cell_rd),
        // cell out
        .cell_valid_out(cell_valid_out),
        // statistics
        .pd_global_queue_len(pd_global_queue_len),
        .total_pd(total_pd),
        .accepted_pd(accepted_pd),
        .dropped_pd(dropped_pd),
        .buffered_pd(buffered_pd),
        .free_wbuffer_cells(free_wbuffer_cells),
        // cell write request to dram
        .cell_dram_write(cell_dram_write),
        .cell_dram_write_addr(cell_dram_write_addr),
        .cell_dram_write_en(cell_dram_write_en),
        .cell_dram_write_port(cell_dram_write_port),
        .cell_dram_write_pd_id(cell_dram_write_pd_id),
        .cell_dram_write_axi_port(cell_dram_write_axi_port),
        .cell_read_dram_prefetch_addr(cell_read_dram_prefetch_addr),
        .next_wbuffer_addr(next_wbuffer_addr),
        // cell read from dram
        .cell_dram_read(cell_dram_read),
        .cell_dram_meta(cell_dram_meta),
        .cell_dram_valid(cell_dram_valid),
        .cell_dram_rd(cell_dram_rd),
        // cell read request to dram
        .cell_read_dram_addr(cell_read_dram_addr),
        .cell_read_dram_valid(cell_read_dram_valid),
        .cell_read_wbuffer_addr(cell_read_wbuffer_addr),
        .cell_read_dram_pd_id(cell_read_dram_pd_id),
        .cell_read_dram_id(cell_read_dram_id),
        .cell_read_dram_port(cell_read_dram_port),
        .cell_read_dram_axi_port(cell_read_dram_axi_port),
        .cell_read_dram_rd(cell_read_dram_rd),
        // debug
        .d_free_sram_cells(d_free_sram_cells),
        .d_cell_num(d_cell_num),
        .d_pd_global_queue_rd(d_pd_global_queue_rd),
        .d_read_from_sram(d_cell_read_en),
        .d_cell_read_port(d_cell_read_port),
        .d_cell_write_en(d_cell_write_en),
        .d_cell_write_port(d_cell_write_port),
        .d_cell_write_location(d_cell_write_location)
    );

    generate
        if (BUFFER_TYPE == "HBM" || BUFFER_TYPE == "HYBRID") begin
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
        end
    endgenerate

endmodule