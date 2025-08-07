`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07/28/2025 02:03:26 PM
// Design Name: 
// Module Name: switch_core_tb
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


module switch_core_tb(

    );

    parameter PD_WIDTH = 128;
    parameter CELL_DATA_WIDTH = 2048;
    parameter CELL_SRAM_ADDR_WIDTH = 3;
    parameter HBM_BUCKET_ADDR_WIDTH = 20;
    parameter CELL_HBM_ADDR_WIDTH = 23;
    parameter CELL_WBUFFER_ADDR_WIDTH = 6;
    parameter CELL_PREFETCH_ADDR_WIDTH = 8;
    parameter CELL_ID_WIDTH = 64;
    parameter CELL_NUM_WIDTH = 6;
    parameter PKT_LEN_WIDTH = 14;
    parameter PORT_WIDTH = 4;
    parameter PORT_NUM = 4;
    parameter AXI_PORT_NUM = 4;
    parameter AXI_PORT_WIDTH = 4;
    parameter PD_ID_WIDTH = 18;
    parameter PD_NUM_WIDTH = 32;
    localparam INTERLEAVE = 0;
    localparam PARALLEL = 1;
    parameter ADDR_MAP = INTERLEAVE;
    parameter GLOBAL_PD_ADDR_WIDTH = 10;
    parameter PREFETCH_PD_ADDR_WIDTH = 2;
    parameter CELL_GLOBAL_NUM_WIDTH = 20;
    parameter SRAM_READ_DATA_ADDR_WIDTH = 6;

    localparam READ_META_WIDTH = CELL_PREFETCH_ADDR_WIDTH + CELL_ID_WIDTH;

    reg clk;
    reg rst_n;

    reg [PD_WIDTH-1:0] pd_in;
    reg pd_valid_in;
    wire pd_rd;

    wire pd_valid_out;
    wire [PORT_WIDTH-1:0] port_txmit;

    reg [CELL_DATA_WIDTH-1:0] cell_in;
    reg cell_valid_in;
    wire cell_rd;

    wire cell_valid_out;

    wire [CELL_DATA_WIDTH-1:0] cell_dram_write;
    wire [CELL_HBM_ADDR_WIDTH-1:0] cell_dram_write_addr;
    wire cell_dram_write_en;
    wire [PORT_WIDTH-1:0] cell_dram_write_port;
    wire [AXI_PORT_WIDTH-1:0] cell_dram_write_axi_port;
    reg [CELL_WBUFFER_ADDR_WIDTH-1:0] next_wbuffer_addr [0:AXI_PORT_NUM-1];
    reg [CELL_DATA_WIDTH-1:0] cell_dram_read;
    reg [CELL_WBUFFER_ADDR_WIDTH-1:0] cell_dram_prefetch_addr;
    reg [CELL_ID_WIDTH-1:0] cell_dram_id;
    wire [READ_META_WIDTH-1:0] cell_dram_meta;
    reg [PORT_WIDTH-1:0] cell_dram_read_port;
    reg cell_dram_valid;
    wire cell_dram_rd;
    // cell read request to dram
    wire [CELL_HBM_ADDR_WIDTH-1:0] cell_read_dram_addr;
    wire cell_read_dram_valid;
    wire [CELL_WBUFFER_ADDR_WIDTH-1:0] cell_read_wbuffer_addr;
    reg [AXI_PORT_WIDTH-1:0] cell_read_dram_axi_port;
    wire [PD_ID_WIDTH-1:0] cell_read_dram_pd_id;
    wire [CELL_ID_WIDTH-1:0] cell_read_dram_id;
    wire [PORT_WIDTH-1:0] cell_read_dram_port;
    wire [CELL_PREFETCH_ADDR_WIDTH-1:0] cell_read_dram_prefetch_addr;
    reg cell_read_dram_rd;
    // counters
    reg [CELL_WBUFFER_ADDR_WIDTH:0] allocated_wbuffer_cells [0:AXI_PORT_NUM-1];
    wire [PD_NUM_WIDTH:0] total_pd;
    wire [PD_NUM_WIDTH:0] accepted_pd;
    wire [PD_NUM_WIDTH:0] dropped_pd;
    wire [PD_NUM_WIDTH:0] buffered_pd;
    wire [CELL_GLOBAL_NUM_WIDTH:0] pd_global_queue_len [0:PORT_NUM-1];

    // debug
    wire [PD_WIDTH-1:0] d_pd_admin;
    wire d_pd_admin_valid;
    wire d_pd_admin_drop;
    wire [PORT_WIDTH-1:0] d_pd_admin_port;
    wire [CELL_DATA_WIDTH-1:0] d_cell_write;
    wire d_cell_write_en;
    wire d_cell_write_location;
    wire [PORT_WIDTH-1:0] d_cell_write_port;
    wire [CELL_SRAM_ADDR_WIDTH-1:0] d_cell_write_sram_addr;
    wire [2:0] d_admin_state;
    wire d_pd_valid_in;
    wire [CELL_NUM_WIDTH-1:0] d_admin_cnt;
    wire [CELL_NUM_WIDTH-1:0] d_cell_num;
    wire [CELL_SRAM_ADDR_WIDTH:0] d_free_sram_cells;
    wire [CELL_SRAM_ADDR_WIDTH-1:0] d_cell_read_sram_addr;
    wire [HBM_BUCKET_ADDR_WIDTH-1:0] d_next_hbm_bucket_addr;
    wire d_pd_global_queue_full [0:AXI_PORT_NUM-1];
    wire d_read_from_sram;
    wire d_read_from_dram;
    wire [PORT_WIDTH-1:0] d_cell_read_port;
    wire d_sram_read_data_fifo_full;
    wire [CELL_PREFETCH_ADDR_WIDTH-1:0] d_cell_sram_prefetch_addr;
    wire [CELL_ID_WIDTH-1:0] d_cell_sram_id;
    wire d_cell_sram_valid;
    wire d_cell_sram_rd;
    wire [SRAM_READ_DATA_ADDR_WIDTH:0] d_sram_read_data_fifo_cnt;
    wire d_sram_read_data_fifo_wr;
    wire [255:0] d_cell_rdy_map;
    wire [CELL_PREFETCH_ADDR_WIDTH-1:0] d_cell_read_prefetch_addr;
    wire [CELL_PREFETCH_ADDR_WIDTH-1:0] d_next_alloc_prefetch_addr;
    wire d_egp_cell_read_en [0:PORT_NUM-1];
    wire [CELL_PREFETCH_ADDR_WIDTH-1:0] d_egp_cell_read_addr [0:PORT_NUM-1];
    wire d_pd_prefetch_queue_full [0:PORT_NUM-1];
    wire [PREFETCH_PD_ADDR_WIDTH:0] d_pd_prefetch_queue_free_slots [0:PORT_NUM-1];

    reg [PKT_LEN_WIDTH-1:0] pkt_len_in;
    reg [CELL_NUM_WIDTH-1:0] cell_num_in;
    reg [PORT_WIDTH-1:0] port_in;

    assign cell_dram_meta = {cell_dram_prefetch_addr, cell_dram_id};
    assign pd_in = {port_in, pkt_len_in, cell_num_in};

    parameter CELL_NUM_START = 0;
    parameter PKT_LEN_START = CELL_NUM_START + CELL_NUM_WIDTH;
    parameter PORT_START = PKT_LEN_START + PKT_LEN_WIDTH;
    parameter PD_ID_START = PORT_START + PORT_WIDTH;
    parameter LOCATION_START = PD_ID_START + PD_ID_WIDTH;

    parameter SRAM_TAIL_START = LOCATION_START + 1;
    parameter SRAM_HEAD_START = SRAM_TAIL_START + CELL_SRAM_ADDR_WIDTH;

    parameter HBM_ADDR_START = LOCATION_START + 1;
    parameter WBUFFER_ADDR_START = HBM_ADDR_START + HBM_BUCKET_ADDR_WIDTH;

    wire [CELL_NUM_WIDTH-1:0] cell_num_out = d_pd_admin[CELL_NUM_WIDTH-1:CELL_NUM_START];
    wire [PKT_LEN_WIDTH-1:0] pkt_len_out = d_pd_admin[PKT_LEN_START+PKT_LEN_WIDTH-1:PKT_LEN_START];
    wire [PORT_WIDTH-1:0] port_out = d_pd_admin[PORT_START+PORT_WIDTH-1:PORT_START];
    wire [PD_ID_WIDTH-1:0] pd_id_out = d_pd_admin[PD_ID_START+PD_ID_WIDTH-1:PD_ID_START];
    wire location_out = d_pd_admin[LOCATION_START];

    wire [CELL_SRAM_ADDR_WIDTH-1:0] cell_sram_head_out = d_pd_admin[SRAM_TAIL_START+CELL_SRAM_ADDR_WIDTH-1:SRAM_TAIL_START];
    wire [CELL_SRAM_ADDR_WIDTH-1:0] cell_sram_tail_out = d_pd_admin[SRAM_HEAD_START+CELL_SRAM_ADDR_WIDTH-1:SRAM_HEAD_START];
    wire [HBM_BUCKET_ADDR_WIDTH-1:0] cell_hbm_addr_out = d_pd_admin[HBM_ADDR_START+HBM_BUCKET_ADDR_WIDTH-1:HBM_ADDR_START];
    wire [CELL_WBUFFER_ADDR_WIDTH-1:0] cell_wbuffer_addr_out = d_pd_admin[WBUFFER_ADDR_START+CELL_WBUFFER_ADDR_WIDTH-1:WBUFFER_ADDR_START];

    switch_core #(
        .PD_WIDTH(PD_WIDTH),
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .CELL_SRAM_ADDR_WIDTH(CELL_SRAM_ADDR_WIDTH),
        .HBM_BUCKET_ADDR_WIDTH(HBM_BUCKET_ADDR_WIDTH),
        .CELL_HBM_ADDR_WIDTH(CELL_HBM_ADDR_WIDTH),
        .CELL_WBUFFER_ADDR_WIDTH(CELL_WBUFFER_ADDR_WIDTH),
        .CELL_PREFETCH_ADDR_WIDTH(CELL_PREFETCH_ADDR_WIDTH),
        .CELL_GLOBAL_NUM_WIDTH(CELL_GLOBAL_NUM_WIDTH),
        .CELL_ID_WIDTH(CELL_ID_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .PKT_LEN_WIDTH(PKT_LEN_WIDTH),
        .PORT_WIDTH(PORT_WIDTH),
        .PORT_NUM(PORT_NUM),
        .AXI_PORT_NUM(AXI_PORT_NUM),
        .AXI_PORT_WIDTH(AXI_PORT_WIDTH),
        .PD_ID_WIDTH(PD_ID_WIDTH),
        .PD_NUM_WIDTH(PD_NUM_WIDTH),
        .ADDR_MAP(ADDR_MAP),
        .GLOBAL_PD_ADDR_WIDTH(GLOBAL_PD_ADDR_WIDTH),
        .PREFETCH_PD_ADDR_WIDTH(PREFETCH_PD_ADDR_WIDTH),
        .SRAM_READ_DATA_ADDR_WIDTH(SRAM_READ_DATA_ADDR_WIDTH)
    ) switch_core_i (
        // debug
        .d_pd_prefetch_queue_free_slots(d_pd_prefetch_queue_free_slots),
        .d_pd_prefetch_queue_full(d_pd_prefetch_queue_full),
        .d_egp_cell_read_addr(d_egp_cell_read_addr),
        .d_egp_cell_read_en(d_egp_cell_read_en),
        .d_next_alloc_prefetch_addr(d_next_alloc_prefetch_addr),
        .d_cell_read_prefetch_addr(d_cell_read_prefetch_addr),
        .d_cell_rdy_map(d_cell_rdy_map),
        .d_sram_read_data_fifo_wr(d_sram_read_data_fifo_wr),
        .d_sram_read_data_fifo_cnt(d_sram_read_data_fifo_cnt),
        .d_cell_sram_rd(d_cell_sram_rd),
        .d_sram_read_data_fifo_full(d_sram_read_data_fifo_full),
        .d_cell_sram_valid(d_cell_sram_valid),
        .d_cell_sram_id(d_cell_sram_id),
        .d_cell_sram_prefetch_addr(d_cell_sram_prefetch_addr),
        .d_read_from_sram(d_read_from_sram),
        .d_read_from_dram(d_read_from_dram),
        .d_cell_read_port(d_cell_read_port),
        .d_pd_global_queue_full(d_pd_global_queue_full),
        .d_next_hbm_bucket_addr(d_next_hbm_bucket_addr),
        .d_cell_read_sram_addr(d_cell_read_sram_addr),
        .d_free_sram_cells(d_free_sram_cells),
        .d_cell_num(d_cell_num),
        .d_admin_cnt(d_admin_cnt),
        .d_pd_valid_in(d_pd_valid_in),
        .d_admin_state(d_admin_state),
        .d_cell_write(d_cell_write),
        .d_cell_write_en(d_cell_write_en),
        .d_cell_write_port(d_cell_write_port),
        .d_cell_write_sram_addr(d_cell_write_sram_addr),
        .d_cell_write_location(d_cell_write_location),
        .d_pd_admin(d_pd_admin),
        .d_pd_admin_valid(d_pd_admin_valid),
        .d_pd_admin_drop(d_pd_admin_drop),
        .d_pd_admin_port(d_pd_admin_port),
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
        .cell_dram_write_axi_port(cell_dram_write_axi_port),
        .next_wbuffer_addr(next_wbuffer_addr),
        .cell_dram_read(cell_dram_read),
        .cell_dram_meta(cell_dram_meta),
        .cell_dram_read_port(cell_dram_read_port),
        .cell_dram_valid(cell_dram_valid),
        .cell_dram_rd(cell_dram_rd),
        .cell_read_dram_addr(cell_read_dram_addr),
        .cell_read_dram_valid(cell_read_dram_valid),
        .cell_read_wbuffer_addr(cell_read_wbuffer_addr),
        .cell_read_dram_pd_id(cell_read_dram_pd_id),
        .cell_read_dram_id(cell_read_dram_id),
        .cell_read_dram_axi_port(cell_read_dram_axi_port),
        .cell_read_dram_port(cell_read_dram_port),
        .cell_read_dram_rd(cell_read_dram_rd),
        .cell_read_dram_prefetch_addr(cell_read_dram_prefetch_addr),
        .allocated_wbuffer_cells(allocated_wbuffer_cells),
        .total_pd(total_pd),
        .accepted_pd(accepted_pd),
        .dropped_pd(dropped_pd),
        .buffered_pd(buffered_pd),
        .pd_global_queue_len(pd_global_queue_len)
    );

    always begin
        clk = 1;
        #5;
        clk = 0;
        #5;
    end

    integer i;
    initial begin
        rst_n = 0;
        pd_valid_in = 0;
        cell_valid_in = 0;
        cell_read_dram_rd = 0;
        cell_dram_valid = 0;
        for (i = 0; i < AXI_PORT_NUM; i++) begin
            allocated_wbuffer_cells[i] = 56;
        end
        for (i = 0; i < AXI_PORT_NUM; i++) begin
            next_wbuffer_addr[i] = 0;
        end

        #11
        rst_n = 1;

        #10
        cell_read_dram_rd = 1;
        pd_valid_in = 1;
        cell_valid_in = 1;
        pkt_len_in = 1024;
        cell_num_in = 4;
        port_in = 0;
        cell_in = {256{8'h55}};

        #40
        pd_valid_in = 1;
        cell_valid_in = 1;
        pkt_len_in = 1024;
        cell_num_in = 4;
        port_in = 1;
        cell_in = {256{8'h55}};

        #40
        pd_valid_in = 1;
        cell_valid_in = 1;
        pkt_len_in = 1024;
        cell_num_in = 4;
        port_in = 2;
        cell_in = {256{8'h55}};

        #20
        allocated_wbuffer_cells[0] += 1;

        #10
        allocated_wbuffer_cells[0] += 1;

        #10
        pd_valid_in = 1;
        cell_valid_in = 1;
        pkt_len_in = 1024;
        cell_num_in = 4;
        port_in = 3;
        cell_in = {256{8'h55}};

        allocated_wbuffer_cells[0] += 1;

        #10
        allocated_wbuffer_cells[0] += 1;

        #20

        #10
        pd_valid_in = 1;
        cell_valid_in = 1;

        pkt_len_in = 1024;
        cell_num_in = 4;
        port_in = 2;
        cell_in = {256{8'h55}};

        #40
        pkt_len_in = 1024;
        cell_num_in = 4;
        port_in = 2;
        cell_in = {256{8'h55}};

        #20
        allocated_wbuffer_cells[1] += 1;
        cell_dram_read = {256{8'h55}};
        cell_dram_prefetch_addr = 8;
        cell_dram_id = 8;
        cell_dram_valid = 1;

        #10
        allocated_wbuffer_cells[1] += 1;
        cell_dram_prefetch_addr += 1;
        cell_dram_id += 1;
        cell_dram_valid = 1;

        #10
        pkt_len_in = 1024;
        cell_num_in = 4;
        port_in = 2;
        cell_in = {256{8'h55}};
        allocated_wbuffer_cells[1] += 1;
        cell_dram_prefetch_addr += 1;
        cell_dram_id += 1;
        cell_dram_valid = 1;

        #10
        allocated_wbuffer_cells[1] += 1;
        cell_dram_prefetch_addr += 1;
        cell_dram_id += 1;
        cell_dram_valid = 1;

        #10
        cell_dram_valid = 0;

        #10

        #10
        pkt_len_in = 1024;
        cell_num_in = 4;
        port_in = 2;
        cell_in = {256{8'h55}};

        #40
        pd_valid_in = 1;
        cell_valid_in = 1;

        pkt_len_in = 1024;
        cell_num_in = 4;
        port_in = 2;
        cell_in = {256{8'h55}};
        
        #20
        allocated_wbuffer_cells[2] += 1;
        cell_dram_prefetch_addr = 20;
        cell_dram_id = 20;
        cell_dram_valid = 1;

        #10
        allocated_wbuffer_cells[2] += 1;
        cell_dram_prefetch_addr += 1;
        cell_dram_id += 1;
        cell_dram_valid = 1;

        #10
        pkt_len_in = 1024;
        cell_num_in = 4;
        port_in = 0;
        cell_in = {256{8'h55}};
        allocated_wbuffer_cells[2] += 1;
        cell_dram_prefetch_addr += 1;
        cell_dram_id += 1;
        cell_dram_valid = 1;

        #10
        allocated_wbuffer_cells[2] += 1;
        cell_dram_prefetch_addr += 1;
        cell_dram_id += 1;
        cell_dram_valid = 1;

        #10
        allocated_wbuffer_cells[3] += 1;
        cell_dram_valid = 0;

        #10
        allocated_wbuffer_cells[3] += 1;

        #10
        pkt_len_in = 1024;
        cell_num_in = 4;
        port_in = 2;
        cell_in = {256{8'h55}};
        allocated_wbuffer_cells[3] += 1;

        #10
        allocated_wbuffer_cells[3] += 1;

        #30
        pkt_len_in = 1024;
        cell_num_in = 4;
        port_in = 1;
        cell_in = {256{8'h55}};

        #40
        pd_valid_in = 0;

    end

endmodule
