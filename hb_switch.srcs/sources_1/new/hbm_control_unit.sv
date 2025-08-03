`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07/29/2025 12:31:23 AM
// Design Name: 
// Module Name: hbm_control_unit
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


module hbm_control_unit #(
    parameter TXN_DATA_WIDTH = 2048,
    parameter CELL_WBUFFER_ADDR_WIDTH = 6,
    parameter CELL_PREFETCH_ADDR_WIDTH = 8,
    parameter CELL_HBM_ADDR_WIDTH = 23,
    parameter CELL_RBUFFER_ADDR_WIDTH = 5,
    parameter PD_ID_WIDTH = 20,
    parameter CELL_ID_WIDTH = 64,
    parameter CMD_WIDTH = 1,
    parameter BURST_LENGTH = 4,
    parameter REQ_WIDTH = CELL_HBM_ADDR_WIDTH + CMD_WIDTH + BURST_LENGTH,
    parameter TCQ
)(
    // clock and reset
    input clk,
    input rst_n,
    // cell write request
    input [TXN_DATA_WIDTH-1:0] cell_write,
    input cell_write_en,
    input [PD_ID_WIDTH-1:0] cell_write_pd_id,
    input [CELL_HBM_ADDR_WIDTH-1:0] cell_write_hbm_addr,
    output [CELL_WBUFFER_ADDR_WIDTH-1:0] next_wbuffer_addr,
    output [CELL_WBUFFER_ADDR_WIDTH:0] allocated_wbuffer_cells,
    // cell read request
    input cell_read_en,
    input [CELL_ID_WIDTH-1:0] cell_read_id_in,
    input [CELL_PREFETCH_ADDR_WIDTH-1:0] cell_read_prefetch_addr_in,
    input [CELL_WBUFFER_ADDR_WIDTH-1:0] cell_read_wbuffer_addr,
    input [PD_ID_WIDTH-1:0] cell_read_pd_id,
    input [CELL_HBM_ADDR_WIDTH-1:0] cell_read_hbm_addr,
    // cell read to switch
    output reg [TXN_DATA_WIDTH-1:0] cell_read_to_switch,
    output [CELL_ID_WIDTH-1:0] cell_read_id_out,
    output [CELL_PREFETCH_ADDR_WIDTH-1:0] cell_read_prefetch_addr_out,
    output cell_read_valid_out,
    input cell_read_to_switch_rd,
    // cell read from dram
    input [TXN_DATA_WIDTH-1:0] cell_read_from_dram,
    input cell_read_from_dram_valid,
    output cell_read_from_dram_rd,
    // cell write to dram
    output [TXN_DATA_WIDTH-1:0] cell_write_to_dram,
    output cell_write_to_dram_valid,
    input cell_write_to_dram_rd,
    // request to dram
    output [REQ_WIDTH-1:0] req_to_dram,
    output reg req_to_dram_valid,
    input req_to_dram_rd
    );

    localparam HBM_DATA_WIDTH = 256;

    localparam WRITE_META_WIDTH = TXN_DATA_WIDTH + CELL_HBM_ADDR_WIDTH;
    localparam READ_META_WIDTH = CELL_ID_WIDTH + CELL_PREFETCH_ADDR_WIDTH + CELL_HBM_ADDR_WIDTH;
    localparam WRITE_REQ_WIDTH = CELL_WBUFFER_ADDR_WIDTH + PD_ID_WIDTH;
    localparam READ_REQ_WIDTH = CELL_WBUFFER_ADDR_WIDTH + PD_ID_WIDTH;
    localparam WBUFFER_SIZE = 1 << CELL_WBUFFER_ADDR_WIDTH;
    localparam READ_DATA_WIDTH = CELL_ID_WIDTH + CELL_PREFETCH_ADDR_WIDTH;

    localparam WRITE_META_HBM_ADDR_START = 0;
    localparam WRITE_META_CELL_DATA_START = WRITE_META_HBM_ADDR_START + CELL_HBM_ADDR_WIDTH;
    localparam READ_META_HBM_ADDR_START = 0;
    localparam READ_META_PREFETCH_ADDR_START = READ_META_HBM_ADDR_START + CELL_HBM_ADDR_WIDTH;
    localparam READ_META_CELL_ID_START = READ_META_PREFETCH_ADDR_START + CELL_PREFETCH_ADDR_WIDTH;

    // req out    
    wire [BURST_LENGTH-1:0] burst_len = TXN_DATA_WIDTH / HBM_DATA_WIDTH;
    wire [CELL_HBM_ADDR_WIDTH-1:0] req_to_dram_read_addr;
    wire [CELL_HBM_ADDR_WIDTH-1:0] req_to_dram_write_addr;
    wire [CELL_HBM_ADDR_WIDTH-1:0] req_to_dram_addr;
    wire [TXN_DATA_WIDTH-1:0] req_to_dram_data;
    reg req_type;

    // wbuffer map
    reg wbuffer_valid_map [0:WBUFFER_SIZE-1];
    reg [PD_ID_WIDTH-1:0] wbuffer_pd_id_map [0:WBUFFER_SIZE-1];

    // wbuffer write
    wire [WRITE_META_WIDTH-1:0] wbuffer_write_data;
    
    // wbuffer read
    wire [WRITE_META_WIDTH-1:0] wbuffer_read_data;
    reg wbuffer_bypass;

    // scheduler
    wire wbuffer_addr_sched;
    wire is_read_req;
    wire wbuffer_addr_sched_valid;

    // write req
    wire [WRITE_REQ_WIDTH-1:0] wreq_in;
    wire [WRITE_REQ_WIDTH-1:0] wreq_out;
    wire wreq_fifo_empty;
    wire wreq_rd;

    // read req
    wire [READ_REQ_WIDTH-1:0] rreq_in;
    wire [READ_REQ_WIDTH-1:0] rreq_out;
    wire [READ_META_WIDTH-1:0] rreq_meta_in;
    wire [READ_META_WIDTH-1:0] rreq_meta_out;
    wire rreq_fifo_empty;
    wire rreq_rd;

    // read out to switch
    wire [TXN_DATA_WIDTH-1:0] cell_from_wbuffer;
    wire [TXN_DATA_WIDTH-1:0] cell_from_dram;
    wire [CELL_PREFETCH_ADDR_WIDTH-1:0] cell_from_wbuffer_prefetch_addr;
    wire [CELL_PREFETCH_ADDR_WIDTH-1:0] cell_from_dram_prefetch_addr;
    wire cell_from_wbuffer_valid;
    wire cell_from_dram_valid;
    wire [CELL_ID_WIDTH-1:0] cell_from_wbuffer_id;
    wire [CELL_ID_WIDTH-1:0] cell_from_dram_id;
    reg cell_from_wbuffer_rd;
    reg cell_from_dram_rd;

    // read buffer
    wire [READ_DATA_WIDTH-1:0] read_data_from_wbuffer;
    wire [READ_DATA_WIDTH-1:0] read_data_from_dram;
    wire cell_from_wbuffer_empty;
    wire cell_from_dram_empty;
    wire read_data_from_wbuffer_empty;
    wire read_data_from_dram_empty;

    assign wbuffer_write_data = {cell_write, cell_write_hbm_addr};

    assign wreq_in = {next_wbuffer_addr, cell_write_pd_id};
    assign rreq_in = {cell_read_wbuffer_addr, cell_read_pd_id};
    assign rreq_meta = {cell_read_id_in, cell_read_prefetch_addr_in, cell_read_hbm_addr};

    assign req_to_dram_data = wbuffer_read_data[WRITE_META_CELL_DATA_START+TXN_DATA_WIDTH-1:WRITE_META_CELL_DATA_START];
    assign req_to_dram_write_addr = wbuffer_read_data[WRITE_META_HBM_ADDR_START+CELL_HBM_ADDR_WIDTH-1:WRITE_META_HBM_ADDR_START];
    assign req_to_dram_read_addr = rreq_meta_out[READ_META_HBM_ADDR_START+CELL_HBM_ADDR_WIDTH-1:READ_META_HBM_ADDR_START];
    assign req_to_dram_prefetch_addr = rreq_meta_out[READ_META_PREFETCH_ADDR_START+CELL_PREFETCH_ADDR_WIDTH-1:READ_META_PREFETCH_ADDR_START];
    assign req_to_dram_cell_id = rreq_meta_out[READ_META_CELL_ID_START+CELL_ID_WIDTH-1:READ_META_CELL_ID_START];

    assign req_to_dram_addr = (req_type) ? req_to_dram_write_addr : req_to_dram_read_addr;
    assign req_to_dram = {req_to_dram_addr, req_type, burst_len};
    assign cell_write_to_dram = req_to_dram_data;

    assign cell_from_wbuffer_id = read_data_from_wbuffer[CELL_ID_WIDTH-1:0];
    assign cell_from_dram_id = read_data_from_dram[CELL_ID_WIDTH-1:0];
    assign cell_from_wbuffer_prefetch_addr = read_data_from_wbuffer[CELL_ID_WIDTH+CELL_PREFETCH_ADDR_WIDTH-1:CELL_ID_WIDTH];
    assign cell_from_dram_prefetch_addr = read_data_from_wbuffer[CELL_ID_WIDTH+CELL_PREFETCH_ADDR_WIDTH-1:CELL_ID_WIDTH];

    assign cell_from_wbuffer_valid = (~cell_from_wbuffer_empty) & (~read_data_from_wbuffer_empty);
    assign cell_from_dram_valid = (~cell_from_dram_empty) & (~read_data_from_dram_empty);

    always @(posedge clk) begin
        if (~rst_n) begin
            req_type <= #TCQ 0;
            req_to_dram_valid <= #TCQ 0;
            wbuffer_bypass <= #TCQ 0;
        end
        else begin
            wbuffer_bypass <= #TCQ 0;
            if (wbuffer_addr_sched_valid) begin
                if (is_read_req) begin
                    req_type <= #TCQ 0;
                    req_to_dram_valid <= #TCQ 0;
                    wbuffer_bypass <= #TCQ 1;
                end
                else begin
                    req_type <= #TCQ 1;
                    req_to_dram_valid <= #TCQ 1;
                end
            end
            else begin
                if (is_read_req) begin
                    req_type <= #TCQ 0;
                    req_to_dram_valid <= #TCQ 1;
                end
            end
        end
    end

    integer i;
    always @(posedge clk) begin
        if (~rst_n) begin
            for (i = 0; i < WBUFFER_SIZE; i++) begin
                wbuffer_valid_map[i] <= #TCQ 0;
                wbuffer_pd_id_map[i] <= #TCQ 0;
            end
        end
        begin
            if (cell_write_en) begin
                // set cache valid
                wbuffer_valid_map[next_wbuffer_addr] <= #TCQ 1;
                wbuffer_pd_id_map[next_wbuffer_addr] <= #TCQ cell_write_pd_id;
            end
            if (wbuffer_addr_sched_valid) begin
                wbuffer_valid_map[next_wbuffer_addr] <= #TCQ 0;
                wbuffer_pd_id_map[next_wbuffer_addr] <= #TCQ 0;
            end
        end
    end

    assign cell_read_valid_out = cell_from_dram_valid || cell_from_wbuffer_valid;
    always @(*) begin
        if (cell_from_wbuffer_valid && cell_from_dram_valid) begin
            if (cell_from_wbuffer_id < cell_from_dram_id) begin
                cell_read_to_switch = cell_from_wbuffer;
                cell_from_wbuffer_rd = cell_read_to_switch_rd;
                cell_from_dram_rd = 0;
            end
            else begin
                cell_read_to_switch = cell_from_dram;
                cell_from_dram_rd = cell_read_to_switch_rd;
                cell_from_wbuffer_rd = 0;
            end
        end
        else if (cell_from_wbuffer_valid) begin
            cell_read_to_switch = cell_from_wbuffer;
            cell_from_wbuffer_rd = cell_read_to_switch_rd;
            cell_from_dram_rd = 0;
        end
        else if (cell_from_dram_valid) begin
            cell_read_to_switch = cell_from_dram;
            cell_from_dram_rd = cell_read_to_switch_rd;
            cell_from_wbuffer_rd = 0;
        end
        else begin
            cell_from_wbuffer_rd = cell_read_to_switch_rd;
            cell_from_dram_rd = cell_read_to_switch_rd;
        end
    end

    wbuffer #(
        .DATA_WIDTH(WRITE_META_WIDTH),
        .ADDR_WIDTH(CELL_WBUFFER_ADDR_WIDTH),
        .TCQ(TCQ)
    ) wbuffer_i (
        .clk(clk),
        .rst_n(rst_n),
        .rd_en(wbuffer_addr_sched_valid),
        .r_addr(wbuffer_addr_sched),
        .r_data(wbuffer_read_data),
        .wr_en(cell_write_en),
        .w_data(wbuffer_write_data),
        .w_addr(next_wbuffer_addr),
        .next_free_addr(next_wbuffer_addr),
        .alloc_en(cell_write_en),
        .return_addr(wbuffer_addr_sched_valid),
        .free_en(wbuffer_addr_sched_valid)
    );

    hbm_write_req_fifo #(
        .CELL_WBUFFER_ADDR_WIDTH(CELL_WBUFFER_ADDR_WIDTH),
        .PD_ID_WIDTH(PD_ID_WIDTH),
        .TCQ(TCQ)
    ) hbm_write_req_fifo_i (
        .clk(clk),
        .rst_n(rst_n),
        .wr_en(cell_write),
        .din(wreq_in),
        .full(),
        .rd_en(wreq_rd),
        .dout(wreq_out),
        .empty(wreq_fifo_empty)
    );

    hbm_read_meta_fifo #(
        .CELL_PREFETCH_ADDR_WIDTH(CELL_PREFETCH_ADDR_WIDTH),
        .CELL_ID_WIDTH(CELL_ID_WIDTH),
        .CELL_WBUFFER_ADDR_WIDTH(CELL_WBUFFER_ADDR_WIDTH),
        .CELL_HBM_ADDR_WIDTH(CELL_HBM_ADDR_WIDTH),
        .TCQ(TCQ)
    ) hbm_read_meta_fifo_i (
        .clk(clk),
        .rst_n(rst_n),
        .wr_en(cell_read_en),
        .din(rreq_meta_in),
        .full(),
        .rd_en(is_read_req),
        .dout(rreq_meta_out),
        .empty()
    );

    hbm_read_req_fifo #(
        .CELL_WBUFFER_ADDR_WIDTH(CELL_WBUFFER_ADDR_WIDTH),
        .PD_ID_WIDTH(PD_ID_WIDTH),
        .TCQ(TCQ)
    ) hbm_read_req_fifo_i (
        .clk(clk),
        .rst_n(rst_n),
        .wr_en(cell_read_en),
        .din(rreq_in),
        .full(),
        .rd_en(rreq_rd),
        .dout(rreq_out),
        .empty(rreq_fifo_empty)
    );

    read_first_scheduler #(
        .CELL_WBUFFER_ADDR_WIDTH(CELL_WBUFFER_ADDR_WIDTH),
        .PD_ID_WIDTH(PD_ID_WIDTH),
        .TCQ(TCQ)
    ) read_first_scheduler (
        .clk(clk),
        .rst_n(rst_n),
        .read_req_in(rreq_out),
        .read_req_valid(~rreq_fifo_empty),
        .read_req_rd(rreq_rd),
        .write_req_in(wreq_out),
        .write_req_valid(~wreq_fifo_empty),
        .write_req_rd(wreq_rd),
        .wbuffer_addr(wbuffer_addr_sched),
        .wbuffer_addr_valid(wbuffer_addr_sched_valid),
        .is_read_req(is_read_req),
        .req_out_rd(req_to_dram_rd),
        .wbuffer_valid_map(wbuffer_valid_map),
        .wbuffer_pd_id_map(wbuffer_pd_id_map)
    );

    hbm_read_data_fifo #(
        .CELL_PREFETCH_ADDR_WIDTH(CELL_PREFETCH_ADDR_WIDTH),
        .CELL_ID_WIDTH(CELL_ID_WIDTH),
        .CELL_RBUFFER_ADDR_WIDTH(CELL_RBUFFER_ADDR_WIDTH),
        .TCQ(TCQ)
    ) hbm_read_data_fifo_wbuffer_i (
        .clk(clk),
        .rst_n(rst_n),
        .wr_en(wbuffer_bypass),
        .din({req_to_dram_prefetch_addr, req_to_dram_cell_id}),
        .full(),
        .rd_en(cell_from_wbuffer_rd),
        .dout(read_data_from_wbuffer),
        .empty(read_data_from_wbuffer_empty)
    );

    hbm_read_cell_fifo #(
        .CELL_DATA_WIDTH(TXN_DATA_WIDTH),
        .CELL_RBUFFER_ADDR_WIDTH(CELL_RBUFFER_ADDR_WIDTH)
    ) hbm_read_cell_fifo_wbuffer_i (
        .clk(clk),
        .rst_n(rst_n),
        .wr_en(wbuffer_bypass),
        .din(req_to_dram_data),
        .full(),
        .rd_en(cell_from_wbuffer_rd),
        .dout(cell_from_wbuffer),
        .empty(cell_from_wbuffer_empty)
    );

    hbm_read_data_fifo #(
        .CELL_PREFETCH_ADDR_WIDTH(CELL_PREFETCH_ADDR_WIDTH),
        .CELL_ID_WIDTH(CELL_ID_WIDTH),
        .CELL_RBUFFER_ADDR_WIDTH(CELL_RBUFFER_ADDR_WIDTH),
        .TCQ(TCQ)
    ) hbm_read_data_fifo_dram_i (
        .clk(clk),
        .rst_n(rst_n),
        .wr_en(cell_read_from_dram_valid),
        .din({req_to_dram_prefetch_addr, req_to_dram_cell_id}),
        .full(),
        .rd_en(cell_from_dram_rd),
        .dout(read_data_from_dram),
        .empty(read_data_from_dram_empty)
    );

    hbm_read_cell_fifo #(
        .CELL_DATA_WIDTH(TXN_DATA_WIDTH),
        .CELL_RBUFFER_ADDR_WIDTH(CELL_RBUFFER_ADDR_WIDTH)
    ) hbm_read_cell_fifo_dram_i (
        .clk(clk),
        .rst_n(rst_n),
        .wr_en(cell_read_from_dram_valid),
        .din(cell_read_from_dram),
        .full(~cell_read_from_dram_rd),
        .rd_en(cell_from_dram_rd),
        .dout(cell_from_dram),
        .empty(cell_from_dram_empty)
    );

endmodule
