`timescale 1ns / 1ps

module switch_core #(
    parameter PD_WIDTH = 128,
    parameter CELL_DATA_WIDTH = 2048,
    parameter CELL_SRAM_ADDR_WIDTH = 12,
    parameter HBM_BUCKET_ADDR_WIDTH = 20,
    parameter CELL_HBM_ADDR_WIDTH = 23,
    parameter CELL_WBUFFER_ADDR_WIDTH = 6,
    parameter CELL_PREFETCH_ADDR_WIDTH = 8,
    parameter CELL_ID_WIDTH = 64,
    parameter CELL_NUM_WIDTH = 6,
    parameter CELL_GLOBAL_NUM_WIDTH = 20,
    parameter PKT_LEN_WIDTH = 14,
    parameter PORT_WIDTH = 4,
    parameter PORT_NUM = 4,
    parameter AXI_PORT_NUM = 4,
    parameter AXI_PORT_WIDTH = 4,
    parameter PD_ID_WIDTH = 18,
    parameter PD_NUM_WIDTH = 32,
    localparam READ_META_WIDTH = CELL_PREFETCH_ADDR_WIDTH + CELL_ID_WIDTH,
    localparam INTERLEAVE = 0,
    localparam PARALLEL = 1,
    parameter ADDR_MAP = INTERLEAVE,
    parameter GLOBAL_PD_FIFO_DEPTH = 1 << 10,
    parameter PREFETCH_PD_FIFO_DEPTH = 1 << 4,
    parameter SRAM_READ_DATA_FIFO_DEPTH = 6,
    parameter TCQ = 1
)(
    // clock and reset
    input clk,
    input rst_core_n,
    input rst_prefetch_n,
    // PD in
    input [PD_WIDTH-1:0] pd_in,
    input pd_valid_in,
    output pd_rd,
    // PD out
    output pd_valid_out,
    output [PORT_WIDTH-1:0] port_txmit,
    // cell in
    input [CELL_DATA_WIDTH-1:0] cell_in,
    input cell_valid_in,
    output cell_rd,
    // cell out
    output cell_valid_out,
    // cell write request to dram
    output [CELL_DATA_WIDTH-1:0] cell_dram_write,
    output [CELL_HBM_ADDR_WIDTH-1:0] cell_dram_write_addr,
    output cell_dram_write_en,
    output [PORT_WIDTH-1:0] cell_dram_write_port,
    output [PD_ID_WIDTH-1:0] cell_dram_write_pd_id,
    output [AXI_PORT_WIDTH-1:0] cell_dram_write_axi_port, // determines which hbm channel to write,
    output [CELL_PREFETCH_ADDR_WIDTH-1:0] cell_read_dram_prefetch_addr,
    input [CELL_WBUFFER_ADDR_WIDTH-1:0] next_wbuffer_addr [0:AXI_PORT_NUM-1],
    // cell read from dram
    input [CELL_DATA_WIDTH-1:0] cell_dram_read,
    input [READ_META_WIDTH-1:0] cell_dram_meta,
    input [PORT_WIDTH-1:0] cell_dram_read_port,
    input cell_dram_valid,
    output cell_dram_rd,
    // cell read request to dram
    output [CELL_HBM_ADDR_WIDTH-1:0] cell_read_dram_addr,
    output cell_read_dram_valid,
    output [CELL_WBUFFER_ADDR_WIDTH-1:0] cell_read_wbuffer_addr,
    output [PD_ID_WIDTH-1:0] cell_read_dram_pd_id,
    output [CELL_ID_WIDTH-1:0] cell_read_dram_id,
    output [PORT_WIDTH-1:0] cell_read_dram_port,
    output [AXI_PORT_WIDTH-1:0] cell_read_dram_axi_port,
    input cell_read_dram_rd,
    // counters
    input [CELL_WBUFFER_ADDR_WIDTH:0] allocated_wbuffer_cells [0:AXI_PORT_NUM-1],
    output [PD_NUM_WIDTH:0] total_pd,
    output [PD_NUM_WIDTH:0] accepted_pd,
    output [PD_NUM_WIDTH:0] dropped_pd,
    output [PD_NUM_WIDTH:0] buffered_pd,
    output [CELL_GLOBAL_NUM_WIDTH:0] pd_global_queue_len [0:PORT_NUM-1],
    // start signal
    output reg start_probe,
    // debug
    output [PD_WIDTH-1:0] d_pd_admin,
    output d_pd_admin_valid,
    output [PORT_WIDTH-1:0] d_pd_admin_port,
    output d_pd_admin_drop,
    output [CELL_DATA_WIDTH-1:0] d_cell_write,
    output d_cell_write_en,
    output d_cell_write_location,
    output [PORT_WIDTH-1:0] d_cell_write_port,
    output [CELL_SRAM_ADDR_WIDTH-1:0] d_cell_write_sram_addr,
    output [2:0] d_admin_state,
    output d_pd_valid_in,
    output [CELL_NUM_WIDTH-1:0] d_admin_cnt,
    output [CELL_NUM_WIDTH-1:0] d_cell_num,
    output [CELL_SRAM_ADDR_WIDTH:0] d_free_sram_cells,
    output [CELL_SRAM_ADDR_WIDTH-1:0] d_cell_read_sram_addr,
    output [HBM_BUCKET_ADDR_WIDTH-1:0] d_next_hbm_bucket_addr,
    output d_pd_global_queue_rd [0:AXI_PORT_NUM-1],
    output d_read_from_sram,
    output d_read_from_dram,
    output [PORT_WIDTH-1:0] d_cell_read_port,
    output d_sram_read_data_fifo_full,
    output d_cell_sram_valid,
    output [CELL_ID_WIDTH-1:0] d_cell_sram_id,
    output [CELL_PREFETCH_ADDR_WIDTH-1:0] d_cell_sram_prefetch_addr,
    output d_cell_sram_rd,
    output [$clog2(SRAM_READ_DATA_FIFO_DEPTH):0] d_sram_read_data_fifo_cnt,
    output d_sram_read_data_fifo_wr,
    output [255:0] d_cell_rdy_map,
    output [CELL_PREFETCH_ADDR_WIDTH-1:0] d_cell_read_prefetch_addr,
    output [CELL_PREFETCH_ADDR_WIDTH-1:0] d_next_alloc_prefetch_addr,
    output d_egp_cell_read_en [0:PORT_NUM-1],
    output [CELL_PREFETCH_ADDR_WIDTH-1:0] d_egp_cell_read_addr [0:PORT_NUM-1],
    output [$clog2(PREFETCH_PD_FIFO_DEPTH):0] d_pd_prefetch_queue_free_slots [0:PORT_NUM-1]
    );

    localparam SRAM_READ_DATA_WIDTH = CELL_ID_WIDTH + CELL_PREFETCH_ADDR_WIDTH + CELL_DATA_WIDTH;

    localparam READ_DATA_START = 0;
    localparam READ_DATA_META_START = READ_DATA_START + CELL_DATA_WIDTH;

    // pd id alloc port
    wire alloc_pd_id;
    wire [PD_ID_WIDTH-1:0] next_pd_id;

    // pd id free port
    wire [PD_ID_WIDTH-1:0] return_pd_id;

    // hbm bucket list alloc port
    wire alloc_bucket;
    wire [HBM_BUCKET_ADDR_WIDTH-1:0] next_hbm_bucket_addr;

    // hbm bucket list free port
    wire free_bucket;
    wire [HBM_BUCKET_ADDR_WIDTH-1:0] return_hbm_bucket_addr;

    // cell memory write port
    wire [CELL_DATA_WIDTH-1:0] cell_write;
    wire cell_write_en;
    wire [PORT_WIDTH-1:0] cell_write_port;

    wire [CELL_DATA_WIDTH-1:0] cell_sram_write;
    wire [CELL_SRAM_ADDR_WIDTH-1:0] cell_sram_write_addr;
    wire cell_sram_write_en;
    wire cell_write_to_dram;
    wire [PORT_WIDTH-1:0] cell_sram_write_port;

    // sram read data in
    wire [CELL_SRAM_ADDR_WIDTH-1:0] cell_read_sram_addr;
    wire cell_read_sram_valid;
    wire [PORT_WIDTH-1:0] cell_read_sram_port;
    wire [CELL_ID_WIDTH-1:0] cell_read_sram_id;
    wire [CELL_PREFETCH_ADDR_WIDTH-1:0] cell_read_sram_prefetch_addr;

    // cell memory read
    wire [CELL_DATA_WIDTH-1:0] cell_sram_data;
    reg [CELL_PREFETCH_ADDR_WIDTH-1:0] sram_data_prefetch_addr;
    reg [CELL_ID_WIDTH-1:0] sram_data_cell_id;

    // sram read data out
    wire [READ_META_WIDTH-1:0] cell_sram_meta;
    wire cell_sram_valid;
    wire [CELL_DATA_WIDTH-1:0] cell_sram_read;

    // cell addr memory free port
    wire [CELL_SRAM_ADDR_WIDTH-1:0] next_cell_sram_addr;
    wire cell_read_first_addr;

    // statistics counters
    wire [CELL_SRAM_ADDR_WIDTH:0] free_sram_cells;
    wire [CELL_WBUFFER_ADDR_WIDTH:0] free_wbuffer_cells [0:AXI_PORT_NUM-1];
    wire pd_global_queue_rd [0:PORT_NUM-1];

    // pd from admission to queuing system
    wire [PD_WIDTH-1:0] pd_admin;
    wire pd_admin_valid;
    wire [PORT_WIDTH-1:0] pd_admin_port;
    wire pd_admin_drop;

    // pd from queuing system to prefetch buffer
    wire [PD_WIDTH-1:0] pd_sch;
    wire pd_sch_valid;
    wire pd_sch_rd;
    wire [$clog2(PREFETCH_PD_FIFO_DEPTH):0] pd_prefetch_queue_free_slots [0:PORT_NUM-1];
    reg pd_prefetch_queue_full [0:PORT_NUM-1];

    // sram read request fifo
    wire [SRAM_READ_DATA_WIDTH-1:0] sram_read_data_out;
    wire sram_read_data_empty;
    wire sram_read_data_rd; // whether to pop current read request
    reg sram_read_data_wr = 0;
    wire sram_read_data_full;
    wire [SRAM_READ_DATA_WIDTH-1:0] sram_read_data_in;

    // prefetch request
    wire [CELL_ID_WIDTH-1:0] cell_read_id;
    wire [CELL_PREFETCH_ADDR_WIDTH-1:0] cell_read_prefetch_addr;
    wire [PORT_WIDTH-1:0] cell_read_port;

    assign cell_read_sram_prefetch_addr = cell_read_prefetch_addr;
    assign cell_read_dram_prefetch_addr = cell_read_prefetch_addr;
    assign cell_read_sram_id = cell_read_id;
    assign cell_read_dram_id = cell_read_id;
    assign cell_read_sram_port = cell_read_port;
    assign cell_read_dram_port = cell_read_port;

    assign cell_sram_write = cell_write;
    assign cell_dram_write = cell_write;
    assign cell_sram_write_en = cell_write_en & (~cell_write_to_dram);
    assign cell_dram_write_en = cell_write_en & cell_write_to_dram;
    assign cell_sram_write_port = cell_write_port;
    assign cell_dram_write_port = cell_write_port;

    // debug
    assign d_pd_admin = pd_admin;
    assign d_pd_admin_valid = pd_admin_valid;
    assign d_pd_admin_port = pd_admin_port;
    assign d_pd_admin_drop = pd_admin_drop;
    assign d_cell_write = cell_write;
    assign d_cell_write_en = cell_write_en;
    assign d_cell_write_location = cell_write_to_dram;
    assign d_cell_write_port = cell_write_port;
    assign d_cell_write_sram_addr = cell_sram_write_addr;
    assign d_free_sram_cells = free_sram_cells;
    assign d_cell_read_sram_addr = cell_read_sram_addr;
    assign d_next_hbm_bucket_addr = next_hbm_bucket_addr;
    assign d_pd_global_queue_rd = pd_global_queue_rd;
    assign d_read_from_sram = cell_read_sram_valid;
    assign d_read_from_dram = cell_read_dram_valid;
    assign d_cell_read_port = cell_read_port;
    assign d_sram_read_data_fifo_full = sram_read_data_full;
    assign d_cell_sram_id = cell_sram_meta[CELL_ID_WIDTH-1:0];
    assign d_cell_sram_prefetch_addr = cell_sram_meta[READ_META_WIDTH-1:CELL_ID_WIDTH];
    assign d_cell_sram_valid = cell_sram_valid;
    assign d_cell_sram_rd = cell_sram_rd;
    assign d_sram_read_data_fifo_wr = sram_read_data_wr;
    assign d_pd_prefetch_queue_free_slots = pd_prefetch_queue_free_slots;

    (* keep = "true" *) reg rst_int_n = 1'b0;
    (* keep = "true" *) reg rst_admin_n = 1'b0;
    (* keep = "true" *) reg rst_pd_id_n = 1'b0;
    (* keep = "true" *) reg rst_q_sys_n = 1'b0;
    (* keep = "true" *) reg rst_hbm_list_n = 1'b0;
    (* keep = "true" *) reg rst_g_mem_n = 1'b0;
    (* keep = "true" *) reg rst_stat_n = 1'b0;
    (* keep = "true" *) reg rst_sram_data_n = 1'b0;

    always @(posedge clk) begin
        if (rst_core_n) begin
            rst_int_n <= 1'b1;
            rst_admin_n <= 1'b1;
            rst_pd_id_n <= 1'b1;
            rst_q_sys_n <= 1'b1;
            rst_hbm_list_n <= 1'b1;
            rst_g_mem_n <= 1'b1;
            rst_stat_n <= 1'b1;
            rst_sram_data_n <= 1'b1;
        end
    end

    always @(posedge clk) begin
        if (~rst_int_n) begin
            start_probe <= #TCQ 0;
        end
        else begin
            start_probe <= #TCQ 1;
            // if (cell_read_sram_valid) begin
            //     sram_read_data_wr <= #TCQ 1;
            //     sram_data_prefetch_addr <= #TCQ cell_read_sram_prefetch_addr;
            //     sram_data_cell_id <= #TCQ cell_read_sram_id;
            // end
            // else begin
            //     sram_read_data_wr <= #TCQ 0;
            // end
        end
    end

    admission #(
        .PD_WIDTH(PD_WIDTH),
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .CELL_SRAM_ADDR_WIDTH(CELL_SRAM_ADDR_WIDTH),
        .HBM_BUCKET_ADDR_WIDTH(HBM_BUCKET_ADDR_WIDTH),
        .CELL_HBM_ADDR_WIDTH(CELL_HBM_ADDR_WIDTH),
        .CELL_WBUFFER_ADDR_WIDTH(CELL_WBUFFER_ADDR_WIDTH),
        .CELL_GLOBAL_NUM_WIDTH(CELL_GLOBAL_NUM_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .PKT_LEN_WIDTH(PKT_LEN_WIDTH),
        .PORT_WIDTH(PORT_WIDTH),
        .PORT_NUM(PORT_NUM),
        .AXI_PORT_NUM(AXI_PORT_NUM),
        .AXI_PORT_WIDTH(AXI_PORT_WIDTH),
        .PD_ID_WIDTH(PD_ID_WIDTH),
        .ADDR_MAP(ADDR_MAP),
        .TCQ(TCQ)
    ) admission_i (
        // debug
        .d_cell_num(d_cell_num),
        .d_cnt(d_admin_cnt),
        .d_state(d_admin_state),
        .d_pd_valid_in(d_pd_valid_in),
        .clk(clk),
        .rst_n(rst_admin_n),
        .next_pd_id(next_pd_id),
        .alloc_id(alloc_pd_id),
        .pd_in(pd_in),
        .pd_valid_in(pd_valid_in),
        .pd_rd(pd_rd),
        .pd_out(pd_admin),
        .pd_valid_out(pd_admin_valid),
        .pd_drop(pd_admin_drop),
        .pd_port(pd_admin_port),
        .cell_in(cell_in),
        .cell_valid_in(cell_valid_in),
        .cell_rd(cell_rd),
        .cell_write(cell_write),
        .cell_write_en(cell_write_en),
        .cell_write_location(cell_write_to_dram),
        .cell_write_port(cell_write_port),
        .cell_write_pd_id(cell_dram_write_pd_id),
        .cell_write_sram_addr(cell_sram_write_addr),
        .cell_write_dram_axi_port(cell_dram_write_axi_port),
        .next_hbm_bucket_addr(next_hbm_bucket_addr),
        .cell_write_hbm_addr(cell_dram_write_addr),
        .alloc_bucket(alloc_bucket),
        .next_wbuffer_addr(next_wbuffer_addr),
        .free_sram_cells(free_sram_cells),
        .pd_global_queue_len(pd_global_queue_len),
        .pd_global_queue_rd(pd_global_queue_rd),
        .free_wbuffer_cells(free_wbuffer_cells)
    );

    pd_id_list #(
        .PD_ID_WIDTH(PD_ID_WIDTH),
        .TCQ(TCQ)
    ) pd_id_list_i (
        .clk(clk),
        .rst_n(rst_pd_id_n),
        .alloc_en(alloc_pd_id),
        .next_pd_id(next_pd_id),
        .free_en(pd_valid_out),
        .return_pd_id(return_pd_id)
    );

    queuing_system #(
        .PD_WIDTH(PD_WIDTH),
        .GLOBAL_PD_FIFO_DEPTH(GLOBAL_PD_FIFO_DEPTH),
        .PREFETCH_PD_FIFO_DEPTH(PREFETCH_PD_FIFO_DEPTH),
        .PORT_NUM(PORT_NUM),
        .PORT_WIDTH(PORT_WIDTH),
        .TCQ(TCQ)
    ) queuing_system_i (
        .clk(clk),
        .rst_n(rst_q_sys_n),
        .pd_in(pd_admin),
        .pd_valid_in(pd_admin_valid),
        .pd_port(pd_admin_port),
        .pd_global_queue_rd(pd_global_queue_rd),
        .pd_out(pd_sch),
        .pd_valid_out(pd_sch_valid),
        .pd_rd_out(pd_sch_rd),
        .pd_prefetch_queue_free_slots(pd_prefetch_queue_free_slots)
    );

    hbm_bucket_list #(
        .HBM_BUCKET_ADDR_WIDTH(HBM_BUCKET_ADDR_WIDTH),
        .TCQ(TCQ)
    ) hbm_bucket_list_i (
        .clk(clk),
        .rst_n(rst_hbm_list_n),
        .alloc_en(alloc_bucket),
        .next_hbm_bucket_addr(next_hbm_bucket_addr),
        .free_en(free_bucket),
        .return_hbm_bucket_addr(return_hbm_bucket_addr)
    );

    prefetch_buffer #(
        .PD_WIDTH(PD_WIDTH),
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .CELL_SRAM_ADDR_WIDTH(CELL_SRAM_ADDR_WIDTH),
        .HBM_BUCKET_ADDR_WIDTH(HBM_BUCKET_ADDR_WIDTH),
        .CELL_HBM_ADDR_WIDTH(CELL_HBM_ADDR_WIDTH),
        .CELL_WBUFFER_ADDR_WIDTH(CELL_WBUFFER_ADDR_WIDTH),
        .CELL_PREFETCH_ADDR_WIDTH(CELL_PREFETCH_ADDR_WIDTH),
        .PD_ID_WIDTH(PD_ID_WIDTH),
        .CELL_ID_WIDTH(CELL_ID_WIDTH),
        .PREFETCH_PD_FIFO_DEPTH(PREFETCH_PD_FIFO_DEPTH),
        .PORT_NUM(PORT_NUM),
        .PORT_WIDTH(PORT_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .PKT_LEN_WIDTH(PKT_LEN_WIDTH),
        .ADDR_MAP(ADDR_MAP),
        .TCQ(TCQ)
    ) prefetch_buffer_i (
        .clk(clk),
        .rst_n(rst_prefetch_n),
        .pd_in(pd_sch),
        .pd_valid_in(pd_sch_valid),
        .pd_rd(pd_sch_rd),
        .pd_id_out(return_pd_id),
        .pd_valid_out(pd_valid_out),
        .port_txmit(port_txmit),
        .free_bucket(free_bucket),
        .return_hbm_bucket_addr(return_hbm_bucket_addr),
        .cell_sram(cell_sram_read),
        .cell_sram_meta(cell_sram_meta),
        .cell_sram_valid(cell_sram_valid),
        .cell_sram_rd(cell_sram_rd),
        .cell_dram(cell_dram_read),
        .cell_dram_meta(cell_dram_meta),
        .cell_dram_valid(cell_dram_valid),
        .cell_dram_rd(cell_dram_rd),
        .cell_valid_out(cell_valid_out),
        .cell_read_sram_addr(cell_read_sram_addr),
        .cell_read_first_addr(cell_read_first_addr),
        .cell_read_dram_addr(cell_read_dram_addr),
        .cell_read_wbuffer_addr(cell_read_wbuffer_addr),
        .cell_read_id(cell_read_id),
        .cell_read_pd_id(cell_read_dram_pd_id),
        .cell_read_port(cell_read_port),
        .cell_read_dram_axi_port(cell_read_dram_axi_port),
        .cell_prefetch_addr(cell_read_prefetch_addr),
        .read_from_sram(cell_read_sram_valid),
        .read_from_dram(cell_read_dram_valid),
        .next_cell_sram_addr(next_cell_sram_addr),
        .pd_prefetch_queue_free_slots(pd_prefetch_queue_free_slots),
        .d_cell_rdy_map(d_cell_rdy_map),
        .d_cell_read_prefetch_addr(d_cell_read_prefetch_addr),
        .d_next_alloc_prefetch_addr(d_next_alloc_prefetch_addr),
        .d_egp_cell_read_en(d_egp_cell_read_en),
        .d_egp_cell_read_addr(d_egp_cell_read_addr)
    );

    global_shared_mem #(
        .DATA_WIDTH(CELL_DATA_WIDTH),
        .ADDR_WIDTH(CELL_SRAM_ADDR_WIDTH)
    ) global_shared_mem_i (
        .clk(clk),
        .rst_n(rst_g_mem_n),
        .rd_en(cell_read_sram_valid),
        .r_addr(cell_read_sram_addr),
        .r_data(cell_sram_data),
        .wr_en(cell_sram_write_en),
        .w_addr(cell_sram_write_addr),
        .w_data(cell_sram_write),
        .next_free_addr(cell_sram_write_addr),
        .alloc_en(cell_sram_write_en),
        .return_addr(cell_read_sram_addr),
        .free_en(cell_read_sram_valid),
        .cell_read_first_addr(cell_read_first_addr)
    );

    statistics #(
        .PORT_NUM(PORT_NUM),
        .PORT_WIDTH(PORT_WIDTH),
        .AXI_PORT_NUM(AXI_PORT_NUM),
        .CELL_GLOBAL_NUM_WIDTH(CELL_GLOBAL_NUM_WIDTH),
        .CELL_SRAM_ADDR_WIDTH(CELL_SRAM_ADDR_WIDTH),
        .CELL_WBUFFER_ADDR_WIDTH(CELL_WBUFFER_ADDR_WIDTH),
        .PD_NUM_WIDTH(PD_NUM_WIDTH),
        .TCQ(TCQ)
    ) statistics_i (
        .clk(clk),
        .rst_n(rst_stat_n),
        .total_pd(total_pd),
        .accepted_pd(accepted_pd),
        .dropped_pd(dropped_pd),
        .buffered_pd(buffered_pd),
        .free_sram_cells(free_sram_cells),
        .free_wbuffer_cells(free_wbuffer_cells),
        .allocated_wbuffer_cells(allocated_wbuffer_cells),
        .pd_global_queue_len(pd_global_queue_len),
        .pd_enqueue(pd_admin_valid),
        .pd_dequeue(pd_sch_valid & pd_sch_rd),
        .pd_drop(pd_admin_drop),
        .cell_write_en(cell_write_en),
        .cell_write_to_dram(cell_write_to_dram),
        .cell_write_port(cell_write_port),
        .cell_read_en(cell_read_sram_valid | cell_read_dram_valid),
        .cell_read_from_dram(cell_read_dram_valid),
        .cell_read_port(cell_read_port)
    );

    reg cell_sram_meta_valid_r1;
    reg cell_sram_meta_valid_r2;

    reg cell_sram_data_valid_r1;
    reg cell_sram_data_valid_r2;

    always @(posedge clk) begin
        if (~rst_int_n) begin
            cell_sram_data_valid_r1 <= 1'b0;
            cell_sram_data_valid_r2 <= 1'b0;
            cell_sram_meta_valid_r1 <= 1'b0;
            cell_sram_meta_valid_r2 <= 1'b0;
        end
        else if (cell_read_sram_valid) begin
            cell_sram_data_valid_r1 <= cell_read_sram_valid;
            cell_sram_data_valid_r2 <= cell_sram_data_valid_r1;
            cell_sram_meta_valid_r1 <= cell_read_sram_valid;
            cell_sram_meta_valid_r2 <= cell_sram_meta_valid_r1;
        end
    end

    reg [CELL_DATA_WIDTH-1:0] cell_sram_data_r1;

    reg [READ_META_WIDTH-1:0] cell_sram_meta_r1;
    reg [READ_META_WIDTH-1:0] cell_sram_meta_r2;

    always @(posedge clk) begin
        if (~rst_int_n) begin
            cell_sram_data_r1 <= 0;
            cell_sram_meta_r1 <= 0;
            cell_sram_meta_r2 <= 0;
        end
        else begin
            cell_sram_data_r1 <= cell_sram_data;
            cell_sram_meta_r1 <= {cell_read_prefetch_addr, cell_read_id};
            cell_sram_meta_r2 <= cell_sram_meta_r1;
        end
    end

    wire cell_sram_meta_valid;
    wire cell_sram_data_valid;
    assign cell_sram_valid = cell_sram_meta_valid & cell_sram_data_valid;

    // sram_read_data_fifo #(
    //     .CELL_PREFETCH_ADDR_WIDTH(CELL_PREFETCH_ADDR_WIDTH),
    //     .CELL_ID_WIDTH(CELL_ID_WIDTH),
    //     .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
    //     .SRAM_READ_DATA_ADDR_WIDTH(SRAM_READ_DATA_ADDR_WIDTH),
    //     .TCQ(TCQ)
    // ) sram_read_data_fifo_i (
    //     .clk(clk),
    //     .rst_n(rst_sram_data_n),
    //     .rd_en(cell_sram_rd),
    //     .dout(sram_read_data_out),
    //     .empty(sram_read_data_empty),
    //     .wr_en(sram_read_data_wr),
    //     .din(sram_read_data_in),
    //     .full(sram_read_data_full),
    //     .d_cnt(d_sram_read_data_fifo_cnt)
    // );

    fwft_fifo #(
        .DATA_WIDTH(CELL_DATA_WIDTH),
        .DEPTH(SRAM_READ_DATA_FIFO_DEPTH)
    ) fwft_fifo_sram_read_data_i (
        .clk(clk),
        .rst_n(rst_sram_data_n),
        .wdata_valid(cell_sram_data_valid_r2),
        .wdata(cell_sram_data_r1),
        .wdata_rd(),
        .rdata_valid(cell_sram_data_valid),
        .rdata(cell_sram_read),
        .rdata_rd(cell_sram_rd)
    );

    fwft_fifo #(
        .DATA_WIDTH(READ_META_WIDTH),
        .DEPTH(SRAM_READ_DATA_FIFO_DEPTH)
    ) fwft_fifo_sram_read_meta_i (
        .clk(clk),
        .rst_n(rst_sram_data_n),
        .wdata_valid(cell_sram_meta_valid_r2),
        .wdata(cell_sram_meta_r2),
        .wdata_rd(),
        .rdata_valid(cell_sram_meta_valid),
        .rdata(cell_sram_meta),
        .rdata_rd(cell_sram_rd)
    );

endmodule
