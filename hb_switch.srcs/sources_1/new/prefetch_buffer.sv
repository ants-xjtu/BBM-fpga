`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07/23/2025 10:40:30 PM
// Design Name: 
// Module Name: prefetch_buffer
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


module prefetch_buffer #(
    parameter PD_WIDTH = 128,
    parameter CELL_DATA_WIDTH = 2048,
    parameter CELL_SRAM_ADDR_WIDTH = 12,
    parameter HBM_BUCKET_ADDR_WIDTH = 20,
    parameter CELL_HBM_ADDR_WIDTH = 23,
    parameter CELL_WBUFFER_ADDR_WIDTH = 6,
    parameter CELL_PREFETCH_ADDR_WIDTH = 8,
    parameter PD_ID_WIDTH = 20,
    parameter CELL_ID_WIDTH = 64,
    parameter PORT_NUM = 4,
    parameter PORT_NUM_WIDTH = 4,
    parameter CELL_NUM_WIDTH = 10,
    parameter PKT_LEN_WIDTH = 14,
    localparam INTERLEAVE = 0,
    localparam PARALLEL = 1,
    parameter ADDR_MAP = INTERLEAVE,
    parameter TCQ = 1
)(
    // clock and reset
    input clk,
    input rst_n,
    // PD in
    input [PD_WIDTH-1:0] PD_in,
    input PD_valid_in,
    output PD_rd,
    // cell in
    input [CELL_DATA_WIDTH-1:0] cell_sram,
    input [CELL_ID_WIDTH-1:0] cell_sram_id,
    input cell_sram_valid,
    input [CELL_PREFETCH_ADDR_WIDTH-1:0] cell_sram_write_addr,
    output cell_sram_rd,
    input [CELL_DATA_WIDTH-1:0] cell_dram,
    input [CELL_ID_WIDTH-1:0] cell_dram_id,
    input cell_dram_valid,
    input [CELL_PREFETCH_ADDR_WIDTH-1:0] cell_dram_write_addr,
    output cell_dram_rd,
    // cell out from egress pipeline
    output cell_valid_out [0:PORT_NUM-1],
    output [CELL_DATA_WIDTH-1:0] cell_out [0:PORT_NUM-1],
    // read request
    output [CELL_SRAM_ADDR_WIDTH-1:0] cell_sram_addr, // cell read addr of sram
    output [CELL_HBM_ADDR_WIDTH-1:0] cell_hbm_addr, // cell read addr of hbm
    output [CELL_WBUFFER_ADDR_WIDTH-1:0] cell_wbuffer_addr, // cell addr of wbuffer
    output [CELL_ID_WIDTH-1:0] cell_id, // cell id from prefetch request
    output [PD_ID_WIDTH-1:0] PD_id, // PD id of this cell
    output [CELL_PREFETCH_ADDR_WIDTH-1:0] cell_write_addr, // cell write addr of prefetch buffer
    output read_from_sram, // whether to read from sram
    output read_from_hbm, // whther to read from hbm
    input [CELL_SRAM_ADDR_WIDTH-1:0] next_cell_sram_addr, // if read from sram, the next cell read addr
    // queue info
    output pd_prefetch_queue_full [0:PORT_NUM-1]
    );

    localparam PREFETCH_BUFFER_SIZE = 1 << CELL_PREFETCH_ADDR_WIDTH; // number of cells in prefetch buffer

    // prefetch read request
    wire to_dram;
    wire cell_read;

    // pd out from prefetch request
    wire [PD_WIDTH-1:0] PD_out;
    wire PD_valid_out;
    wire [PORT_NUM_WIDTH-1:0] PD_port;

    // prefetch cell memory alloc port
    wire alloc_from_prefetch;
    wire [CELL_PREFETCH_ADDR_WIDTH-1:0] cell_alloc_prefetch_addr;
    // prefetch cell memory free port
    wire [CELL_PREFETCH_ADDR_WIDTH-1:0] cell_next_prefetch_addr;
    // prefetch cell memory write port
    wire [CELL_DATA_WIDTH-1:0] cell_write_prefetch_data;
    wire [CELL_PREFETCH_ADDR_WIDTH-1:0] cell_write_prefetch_addr;
    wire cell_write_prefetch_en;
    // prefetch cell memory read port
    reg cell_read_prefetch_en;
    reg [CELL_PREFETCH_ADDR_WIDTH-1:0] cell_read_prefetch_addr;
    wire [CELL_DATA_WIDTH-1:0] cell_read_prefetch_data;

    // whether read data is valid
    reg read_valid;

    // pd prefetch queue read port
    wire pd_prefetch_queue_rd_en [0:PORT_NUM-1];
    wire [PD_WIDTH-1:0] pd_prefetch_queue_dout [0:PORT_NUM-1];
    wire pd_prefetch_queue_empty [0:PORT_NUM-1];

    // pd prefetch queue write port
    reg pd_prefetch_queue_wr_en [0:PORT_NUM-1];
    reg [PD_WIDTH-1:0] pd_prefetch_queue_din [0:PORT_NUM-1];

    // whether cell data is valid
    reg [PREFETCH_BUFFER_SIZE-1:0] cell_rdy_map;

    // egress pipeline read request port
    wire [CELL_PREFETCH_ADDR_WIDTH-1:0] egp_cell_read_addr [0:PORT_NUM-1];
    wire egp_cell_read_en [0:PORT_NUM-1];

    // egress pipeline read data in port
    reg [CELL_PREFETCH_ADDR_WIDTH-1:0] egp_cell_next_read_addr [0:PORT_NUM-1];
    reg [CELL_DATA_WIDTH-1:0] egp_cell_read_data [0:PORT_NUM-1];
    reg egp_cell_next_read_addr_valid [0:PORT_NUM-1];
    reg egp_cell_data_valid [0:PORT_NUM-1];
    
    // store last port enabled
    reg port_en;
    reg [PORT_NUM_WIDTH-1:0] port_enabled;

    assign read_from_sram = cell_read & (~to_dram);
    assign read_from_hbm = cell_read & to_dram;

    prefetch_request #(
        .PD_WIDTH(PD_WIDTH),
        .CELL_SRAM_ADDR_WIDTH(CELL_SRAM_ADDR_WIDTH),
        .HBM_BUCKET_ADDR_WIDTH(HBM_BUCKET_ADDR_WIDTH),
        .CELL_HBM_ADDR_WIDTH(CELL_HBM_ADDR_WIDTH),
        .CELL_WBUFFER_ADDR_WIDTH(CELL_WBUFFER_ADDR_WIDTH),
        .PD_ID_WIDTH(PD_ID_WIDTH),
        .CELL_ID_WIDTH(CELL_ID_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .PKT_LEN_WIDTH(PKT_LEN_WIDTH),
        .PORT_NUM_WIDTH(PORT_NUM_WIDTH),
        .ADDR_MAP(ADDR_MAP),
        .TCQ(TCQ)
    ) prefetch_request_i (
        .clk(clk),
        .rst_n(rst_n),
        .PD_in(PD_in),
        .PD_valid_in(PD_valid_in),
        .PD_rd(PD_rd),
        .PD_out(PD_out),
        .PD_valid_out(PD_valid_out),
        .PD_port(PD_port),
        .cell_sram_read_addr(cell_sram_addr),
        .cell_hbm_read_addr(cell_hbm_addr),
        .cell_wbuffer_addr(cell_wbuffer_addr),
        .cell_id(cell_id),
        .PD_id(PD_id),
        .cell_write_addr(cell_write_addr),
        .location(to_dram),
        .cell_read(cell_read),
        .next_write_addr(cell_alloc_prefetch_addr),
        .next_read_addr(next_cell_sram_addr),
        .alloc(alloc_from_prefetch)
    );
    
    integer j;
    always @(*) begin
        cell_read_prefetch_en = 0;
        for (j = 0; j < PORT_NUM; j++) begin
            if (egp_cell_read_en[j]) begin
                port_en = j;
                cell_read_prefetch_en = 1;
                cell_read_prefetch_addr = egp_cell_read_addr[j];
                break;
            end
        end
    end

    always @(*) begin
        for (j = 0; j < PORT_NUM; j++) begin
            if (read_valid && (j == port_enabled)) begin
                egp_cell_data_valid[j] = 1;
                egp_cell_next_read_addr_valid[j] = 1;
                egp_cell_read_data[j] = cell_read_prefetch_data;
                egp_cell_next_read_addr[j] = cell_next_prefetch_addr;
            end
            else begin
                egp_cell_data_valid[j] = 0;
                egp_cell_next_read_addr_valid[j] = 0;
                egp_cell_read_data[j] = 0;
                egp_cell_next_read_addr[j] = 0;
            end
        end
    end

    always @(*) begin
        for (j = 0; j < PORT_NUM; j++) begin
            if ((j == PD_port) && PD_valid_out) begin
                pd_prefetch_queue_din[j] = PD_out;
                pd_prefetch_queue_wr_en[j] = 1;
            end
            else begin
                pd_prefetch_queue_din[j] = 0;
                pd_prefetch_queue_wr_en[j] = 0;
            end
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            cell_rdy_map <= #TCQ 0;
            port_enabled <= #TCQ 0;
            read_valid <= #TCQ 0;
        end
        begin
            if (cell_write_prefetch_en) begin
                cell_rdy_map[cell_write_prefetch_addr] <= #TCQ 1;
            end
            if (cell_read_prefetch_en) begin
                cell_rdy_map[cell_read_prefetch_addr] <= #TCQ 0;
                port_enabled <= #TCQ port_en;
                read_valid <= #TCQ 1;
            end
            else begin
                read_valid <= #TCQ 0;
            end
        end
    end

    write_arbitrator #(
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .CELL_ADDR_WIDTH(CELL_PREFETCH_ADDR_WIDTH),
        .TCQ(TCQ)
    ) write_arbitrator_i (
        .cell_sram(cell_sram),
        .cell_sram_addr(cell_sram_write_addr),
        .cell_sram_id(cell_sram_id),
        .cell_sram_valid(cell_sram_valid),
        .cell_sram_rd(cell_sram_rd),
        .cell_dram(cell_dram),
        .cell_dram_addr(cell_dram_write_addr),
        .cell_dram_id(cell_dram_valid),
        .cell_dram_valid(cell_dram_valid),
        .cell_dram_rd(cell_dram_rd),
        .cell_out(cell_write_prefetch_data),
        .cell_addr(cell_write_prefetch_addr),
        .cell_out_valid(cell_write_prefetch_en)
    );

    genvar i;
    generate
        for (i = 0; i < PORT_NUM; i++) begin: pd_queue_prefetch
            fwft_fifo #(
                .DATA_WIDTH(PD_WIDTH),
                .DEPTH(PREFETCH_BUFFER_SIZE / PORT_NUM),
                .TCQ(TCQ)
            )(
                .clk(clk),
                .rst_n(rst_n),
                .wr_en(pd_prefetch_queue_wr_en[i]),
                .din(pd_prefetch_queue_din[i]),
                .full(pd_prefetch_queue_full[i]),
                .rd_en(pd_prefetch_queue_rd_en[i]),
                .dout(pd_prefetch_queue_dout[i]),
                .empty(pd_prefetch_queue_empty[i])
            );
        end
    endgenerate

    generate
        for (i = 0; i < PORT_NUM; i++) begin: egress_pipeline
            egress_pipeline #(
                .PORT_ID(i),
                .PORT_NUM(PORT_NUM),
                .CELL_ADDR_WIDTH(CELL_PREFETCH_ADDR_WIDTH),
                .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
                .PD_WIDTH(PD_WIDTH),
                .TCQ(TCQ)
            )(
                .clk(clk),
                .rst_n(rst_n),
                .PD_in(pd_prefetch_queue_dout[i]),
                .PD_valid_in(~pd_prefetch_queue_empty[i]),
                .PD_rd(pd_prefetch_queue_rd_en[i]),
                .cell_in(egp_cell_read_data[i]),
                .cell_in_valid(egp_cell_data_valid[i]),
                .cell_rdy_map(cell_rdy_map),
                .next_cell_addr(egp_cell_next_read_addr[i]),
                .next_cell_addr_valid(egp_cell_next_read_addr_valid[i]),
                .cell_addr(egp_cell_read_addr[i]),
                .cell_read(egp_cell_read_en[i]),
                .cell_out(cell_out[i]),
                .cell_out_valid(cell_valid_out[i])
            );
        end
    endgenerate

    prefetch_shared_mem #(
        .DATA_WIDTH(CELL_DATA_WIDTH),
        .ADDR_WIDTH(CELL_PREFETCH_ADDR_WIDTH)
    ) prefetch_shared_mem_i (
        .clk(clk),
        .rst_n(rst_n),
        .rd_en(cell_read_prefetch_en),
        .r_addr(cell_read_prefetch_addr),
        .r_data(cell_read_prefetch_data),
        .wr_en(cell_write_prefetch_en),
        .w_addr(cell_write_prefetch_addr),
        .w_data(cell_write_prefetch_data),
        .next_free_addr(cell_alloc_prefetch_addr),
        .alloc_en(alloc_from_prefetch),
        .return_addr(cell_read_prefetch_addr),
        .free_en(cell_read_prefetch_en),
        .next_allocated_addr(cell_next_prefetch_addr)
    );

endmodule
