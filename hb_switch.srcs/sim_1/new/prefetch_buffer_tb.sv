`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07/27/2025 01:36:27 AM
// Design Name: 
// Module Name: prefetch_buffer_tb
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


module prefetch_buffer_tb(

    );

    parameter PD_WIDTH = 128;
    parameter CELL_DATA_WIDTH = 2048;
    parameter CELL_SRAM_ADDR_WIDTH = 12;
    parameter HBM_BUCKET_ADDR_WIDTH = 20;
    parameter CELL_HBM_ADDR_WIDTH = 23;
    parameter CELL_WBUFFER_ADDR_WIDTH = 6;
    parameter CELL_PREFETCH_ADDR_WIDTH = 8;
    parameter PD_ID_WIDTH = 18;
    parameter CELL_ID_WIDTH = 64;
    parameter PREFETCH_PD_ADDR_WIDTH = 4;
    parameter PORT_NUM = 4;
    parameter PORT_WIDTH = 4;
    parameter AXI_PORT_WIDTH = 4;
    parameter CELL_NUM_WIDTH = 6;
    parameter PKT_LEN_WIDTH = 14;
    localparam INTERLEAVE = 0;
    localparam PARALLEL = 1;
    parameter ADDR_MAP = INTERLEAVE;
    parameter TCQ = 1;

    localparam READ_META_WIDTH = CELL_PREFETCH_ADDR_WIDTH + CELL_ID_WIDTH;

    reg clk;
    reg rst_n;

    reg [PD_WIDTH-1:0] pd_in;
    reg pd_valid_in;
    wire pd_rd;

    wire [PD_ID_WIDTH-1:0] pd_id_out;
    wire pd_valid_out;
    wire [PORT_WIDTH-1:0] port_txmit;

    wire free_bucket;
    wire [HBM_BUCKET_ADDR_WIDTH-1:0] return_hbm_bucket_addr;

    reg [CELL_DATA_WIDTH-1:0] cell_sram;
    reg [CELL_ID_WIDTH-1:0] cell_sram_id;
    reg cell_sram_valid;
    reg [CELL_PREFETCH_ADDR_WIDTH-1:0] cell_sram_prefetch_addr;
    wire [READ_META_WIDTH-1:0] cell_sram_meta;
    wire cell_sram_rd;
    reg [CELL_DATA_WIDTH-1:0] cell_dram;
    reg [CELL_ID_WIDTH-1:0] cell_dram_id;
    reg cell_dram_valid;
    reg [CELL_PREFETCH_ADDR_WIDTH-1:0] cell_dram_prefetch_addr;
    wire [READ_META_WIDTH-1:0] cell_dram_meta;
    wire cell_dram_rd;

    wire cell_valid_out;

    wire [CELL_SRAM_ADDR_WIDTH-1:0] cell_read_sram_addr;
    wire [CELL_HBM_ADDR_WIDTH-1:0] cell_read_dram_addr;
    wire [CELL_WBUFFER_ADDR_WIDTH-1:0] cell_read_wbuffer_addr;
    wire [CELL_ID_WIDTH-1:0] cell_read_id;
    wire [PD_ID_WIDTH-1:0] cell_read_pd_id;
    wire [PORT_WIDTH-1:0] cell_read_port;
    wire [CELL_PREFETCH_ADDR_WIDTH-1:0] cell_prefetch_addr;
    wire read_from_sram;
    wire read_from_dram;
    reg [CELL_SRAM_ADDR_WIDTH-1:0] next_cell_sram_addr;
    wire [AXI_PORT_WIDTH-1:0] cell_read_dram_axi_port;
    // queue info
    wire pd_prefetch_queue_full [0:PORT_NUM-1];

    reg [CELL_NUM_WIDTH-1:0] cell_num_in;
    reg [PKT_LEN_WIDTH-1:0] pkt_len_in;
    reg [PORT_WIDTH-1:0] port_in;
    reg [PD_ID_WIDTH-1:0] pd_id_in;
    reg location_in;

    reg [CELL_SRAM_ADDR_WIDTH-1:0] cell_sram_head_in;
    reg [CELL_SRAM_ADDR_WIDTH-1:0] cell_sram_tail_in;
    reg [HBM_BUCKET_ADDR_WIDTH-1:0] cell_hbm_addr_in;
    reg [CELL_WBUFFER_ADDR_WIDTH-1:0] cell_wbuffer_addr_in;

    // debug
    wire d_cell_write_prefetch_en;
    wire [CELL_PREFETCH_ADDR_WIDTH-1:0] d_cell_write_prefetch_addr;
    wire [CELL_DATA_WIDTH-1:0] d_cell_write_prefetch_data;
    wire d_cell_read_prefetch_en;
    wire [CELL_PREFETCH_ADDR_WIDTH-1:0] d_cell_read_prefetch_addr;
    wire [CELL_DATA_WIDTH-1:0] d_cell_read_prefetch_data;
    wire [PD_WIDTH-1:0] d_pd_prefetch;
    wire [PORT_WIDTH-1:0] d_pd_prefetch_port;
    wire d_pd_prefetch_valid;
    wire [CELL_PREFETCH_ADDR_WIDTH-1:0] d_cell_next_prefetch_addr;
    wire d_egp_cell_data_valid [0:PORT_NUM-1];
    wire d_egp_cell_next_read_addr_valid [0:PORT_NUM-1];
    wire [CELL_DATA_WIDTH-1:0] d_egp_cell_read_data [0:PORT_NUM-1];
    wire [CELL_PREFETCH_ADDR_WIDTH-1:0] d_egp_cell_next_read_addr [0:PORT_NUM-1];
    wire [255:0] d_cell_rdy_map;
    wire d_alloc_prefetch;
    wire [CELL_PREFETCH_ADDR_WIDTH-1:0] d_last_free_addr;
    wire d_egp_cell_valid_out [0:PORT_NUM-1];
    wire d_egp_pd_valid_out [0:PORT_NUM-1];
    wire [CELL_PREFETCH_ADDR_WIDTH-1:0] d_egp_cell_head [0:PORT_NUM-1];
    wire [CELL_PREFETCH_ADDR_WIDTH-1:0] d_egp_cell_tail [0:PORT_NUM-1];
    wire d_egp_addr_valid [0:PORT_NUM-1];
    wire [1:0] d_egp_state [0:PORT_NUM-1];
    wire [PORT_WIDTH-1:0] d_egp_cnt [0:PORT_NUM-1];
    wire [CELL_PREFETCH_ADDR_WIDTH-1:0] d_egp_cell_read_addr [0:PORT_NUM-1];
    wire d_egp_cell_read_en [0:PORT_NUM-1];
    wire [PORT_WIDTH-1:0] d_port_en;
    wire [PORT_WIDTH-1:0] d_port_enabled;
    wire d_egp_cell_read_en_0 = d_egp_cell_read_en[0];
    wire d_egp_cell_read_en_1 = d_egp_cell_read_en[1];
    wire d_egp_cell_read_en_2 = d_egp_cell_read_en[2];
    wire d_egp_cell_read_en_3 = d_egp_cell_read_en[3];

    parameter SRAM = 1'b0;
    parameter DRAM = 1'b1;

    always @(*) begin
        if (location_in == SRAM) begin
            pd_in = {cell_sram_head_in, cell_sram_tail_in, location_in, pd_id_in, port_in, pkt_len_in, cell_num_in};
        end
        else begin
            pd_in = {cell_wbuffer_addr_in, cell_hbm_addr_in, location_in, pd_id_in, port_in, pkt_len_in, cell_num_in};
        end
    end

    assign cell_sram_meta = {cell_sram_prefetch_addr, cell_sram_id};
    assign cell_dram_meta = {cell_dram_prefetch_addr, cell_dram_id};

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
        .PREFETCH_PD_ADDR_WIDTH(PREFETCH_PD_ADDR_WIDTH),
        .PORT_NUM(PORT_NUM),
        .PORT_WIDTH(PORT_WIDTH),
        .AXI_PORT_WIDTH(AXI_PORT_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .PKT_LEN_WIDTH(PKT_LEN_WIDTH),
        .ADDR_MAP(ADDR_MAP)
    ) prefetch_buffer_i (
        // debug
        .d_cell_write_prefetch_en(d_cell_write_prefetch_en),
        .d_cell_write_prefetch_addr(d_cell_write_prefetch_addr),
        .d_cell_write_prefetch_data(d_cell_write_prefetch_data),
        .d_cell_read_prefetch_en(d_cell_read_prefetch_en),
        .d_cell_read_prefetch_addr(d_cell_read_prefetch_addr),
        .d_cell_read_prefetch_data(d_cell_read_prefetch_data),
        .d_pd_prefetch(d_pd_prefetch),
        .d_pd_prefetch_port(d_pd_prefetch_port),
        .d_pd_prefetch_valid(d_pd_prefetch_valid),
        .d_cell_next_prefetch_addr(d_cell_next_prefetch_addr),
        .d_egp_cell_data_valid(d_egp_cell_data_valid),
        .d_egp_cell_next_read_addr_valid(d_egp_cell_next_read_addr_valid),
        .d_egp_cell_read_data(d_egp_cell_read_data),
        .d_egp_cell_next_read_addr(d_egp_cell_next_read_addr),
        .d_cell_rdy_map(d_cell_rdy_map),
        .d_alloc_prefetch(d_alloc_prefetch),
        .d_last_free_addr(d_last_free_addr),
        .d_egp_cell_valid_out(d_egp_cell_valid_out),
        .d_egp_pd_valid_out(d_egp_pd_valid_out),
        .d_egp_cell_head(d_egp_cell_head),
        .d_egp_cell_tail(d_egp_cell_tail),
        .d_egp_state(d_egp_state),
        .d_egp_addr_valid(d_egp_addr_valid),
        .d_egp_cnt(d_egp_cnt),
        .d_egp_cell_read_addr(d_egp_cell_read_addr),
        .d_egp_cell_read_en(d_egp_cell_read_en),
        .d_port_en(d_port_en),
        .d_port_enabled(d_port_enabled),
        // ports
        .clk(clk),
        .rst_n(rst_n),
        .pd_in(pd_in),
        .pd_valid_in(pd_valid_in),
        .pd_rd(pd_rd),
        .pd_id_out(pd_id_out),
        .pd_valid_out(pd_valid_out),
        .port_txmit(port_txmit),
        .free_bucket(free_bucket),
        .return_hbm_bucket_addr(return_hbm_bucket_addr),
        .cell_sram(cell_sram),
        .cell_sram_meta(cell_sram_meta),
        .cell_sram_valid(cell_sram_valid),
        .cell_sram_rd(cell_sram_rd),
        .cell_dram(cell_dram),
        .cell_dram_meta(cell_dram_meta),
        .cell_dram_valid(cell_dram_valid),
        .cell_dram_rd(cell_dram_rd),
        .cell_valid_out(cell_valid_out),
        .cell_read_sram_addr(cell_read_sram_addr),
        .cell_read_dram_addr(cell_read_dram_addr),
        .cell_read_wbuffer_addr(cell_read_wbuffer_addr),
        .cell_read_id(cell_read_id),
        .cell_read_port(cell_read_port),
        .cell_read_pd_id(cell_read_pd_id),
        .cell_prefetch_addr(cell_prefetch_addr),
        .read_from_sram(read_from_sram),
        .read_from_dram(read_from_dram),
        .next_cell_sram_addr(next_cell_sram_addr),
        .pd_prefetch_queue_full(pd_prefetch_queue_full),
        .cell_read_dram_axi_port(cell_read_dram_axi_port)
    );

    always begin
        clk = 1;
        #5;
        clk = 0;
        #5;
    end

    initial begin
        rst_n = 0;
        pd_valid_in = 0;
        cell_sram_valid = 0;
        cell_dram_valid = 0;

        // first pd to sram, port 0
        #11;
        rst_n = 1;
        pd_valid_in = 1;
        location_in = SRAM;
        cell_num_in = 4;
        pkt_len_in = 1024;
        port_in = 0;
        pd_id_in = 1000;
        cell_sram_head_in = 0;
        cell_sram_tail_in = 3;
        
        #10
        pd_valid_in = 0;

        #10
        next_cell_sram_addr = 1;

        #10
        cell_sram_valid = 1;
        cell_sram = {256{8'hA5}};
        cell_sram_id = 0;
        cell_sram_prefetch_addr = 0;
        next_cell_sram_addr += 1;
        
        #10
        next_cell_sram_addr += 1;
        cell_sram += {256{8'hA5}};
        cell_sram_id += 1;
        cell_sram_prefetch_addr += 1;
       
        #10
        next_cell_sram_addr += 1;
        cell_sram += {256{8'hA5}};
        cell_sram_id += 1;
        cell_sram_prefetch_addr += 1;
        
        #10
        cell_sram += {256{8'hA5}};
        cell_sram_id += 1;
        cell_sram_prefetch_addr += 1;

        #10
        cell_sram_valid = 0;

        // second pd to sram, port 2
        #10
        pd_valid_in = 1;
        port_in = 2;
        pd_id_in += 1;
        cell_sram_head_in = 4;
        cell_sram_tail_in = 7;

        // third pd to sram, port 3
        #10
        port_in = 3;
        pd_id_in += 1;
        cell_sram_head_in = 8;
        cell_sram_tail_in = 11;
        
        #10
        next_cell_sram_addr = 5;
        
        #10
        cell_sram_valid = 1;
        cell_sram += {256{8'hA5}};
        cell_sram_id += 1;
        cell_sram_prefetch_addr += 1;
        next_cell_sram_addr += 1;

        #10
        next_cell_sram_addr += 1;
        cell_sram += {256{8'hA5}};
        cell_sram_id += 1;
        cell_sram_prefetch_addr += 1;

        // fourth pd to sram, port 1
        #10
        port_in = 1;
        pd_id_in += 1;
        cell_sram_head_in = 20;
        cell_sram_tail_in = 23;

        next_cell_sram_addr += 1;
        cell_sram += {256{8'hA5}};
        cell_sram_id += 1;
        cell_sram_prefetch_addr += 1;

        #10

        cell_sram += {256{8'hA5}};
        cell_sram_id += 1;
        cell_sram_prefetch_addr += 1;
        next_cell_sram_addr = 9;

        #10
        next_cell_sram_addr += 1;
        cell_sram += {256{8'hA5}};
        cell_sram_id += 1;
        cell_sram_prefetch_addr += 1;

        #10
        next_cell_sram_addr += 1;
        cell_sram += {256{8'hA5}};
        cell_sram_id += 1;
        cell_sram_prefetch_addr += 1;

        // fifth pd to dram, port 1
        #10
        next_cell_sram_addr += 1;
        cell_sram += {256{8'hA5}};
        cell_sram_id += 1;
        cell_sram_prefetch_addr += 1;

        port_in = 1;
        pd_id_in += 1;
        location_in = DRAM;
        cell_hbm_addr_in = 1024;
        cell_wbuffer_addr_in = 32;
        
        #10
        next_cell_sram_addr = 21;
        cell_sram += {256{8'hA5}};
        cell_sram_id += 1;
        cell_sram_prefetch_addr += 1;

        #10
        cell_sram += {256{8'hA5}};
        cell_sram_id += 1;
        cell_sram_prefetch_addr += 1;
        next_cell_sram_addr += 1;

        #10
        cell_sram += {256{8'hA5}};
        cell_sram_id += 1;
        cell_sram_prefetch_addr += 1;
        next_cell_sram_addr += 1;

        // sixth pd to dram, port 1
        #10
        port_in = 1;
        pd_id_in += 1;
        location_in = DRAM;
        cell_hbm_addr_in = 2048;
        cell_wbuffer_addr_in = 40;
        
        cell_sram += {256{8'hA5}};
        cell_sram_id += 1;
        cell_sram_prefetch_addr += 1;
        next_cell_sram_addr += 1;

        #10
        
        cell_sram += {256{8'hA5}};
        cell_sram_id += 1;
        cell_sram_prefetch_addr += 1;

        #10
        cell_sram_valid = 0;


        #10

        // seventh pd to sram, port 1
        #10
        port_in = 1;
        pd_id_in += 1;
        location_in = SRAM;
        cell_sram_head_in = 24;
        cell_sram_tail_in = 27;

        #10
        

        #10
        
        #10

        #10
        pd_valid_in = 0;

        #10

        #10
        cell_sram_valid = 1;
        cell_sram_id = 24;
        cell_sram += {256{8'hA5}};
        cell_sram_prefetch_addr = 24;

        #10
        cell_sram += {256{8'hA5}};
        cell_sram_id += 1;
        cell_sram_prefetch_addr += 1;

        #10
        cell_sram += {256{8'hA5}};
        cell_sram_id += 1;
        cell_sram_prefetch_addr += 1;

        #10
        cell_sram += {256{8'hA5}};
        cell_sram_id += 1;
        cell_sram_prefetch_addr += 1;

        #10
        cell_sram_valid = 0;

        #40
        cell_dram_valid = 1;
        cell_dram = {256{8'h5A}};
        cell_dram_prefetch_addr = 16;
        cell_dram_id = 16;

        #10
        cell_dram_valid = 0;

        #30
        cell_dram_valid = 1;
        cell_dram += {256{8'h5A}};
        cell_dram_prefetch_addr = 20;
        cell_dram_id = 20;

        #10
        cell_dram_valid = 0;

        #30
        cell_dram_valid = 1;
        cell_dram += {256{8'h5A}};
        cell_dram_prefetch_addr = 17;
        cell_dram_id = 17;

        #10
        cell_dram_valid = 0;

        #30
        cell_dram_valid = 1;
        cell_dram += {256{8'h5A}};
        cell_dram_prefetch_addr = 21;
        cell_dram_id = 21;

        #10
        cell_dram_valid = 0;

        #30
        cell_dram_valid = 1;
        cell_dram += {256{8'h5A}};
        cell_dram_prefetch_addr = 18;
        cell_dram_id = 18;

        #10
        cell_dram_valid = 0;

        #30
        cell_dram_valid = 1;
        cell_dram += {256{8'h5A}};
        cell_dram_prefetch_addr = 22;
        cell_dram_id = 22;

        #10
        cell_dram_valid = 0;

        #30
        cell_dram_valid = 1;
        cell_dram += {256{8'h5A}};
        cell_dram_prefetch_addr = 19;
        cell_dram_id = 19;

        #10
        cell_dram_valid = 0;

        #30
        cell_dram_valid = 1;
        cell_dram += {256{8'h5A}};
        cell_dram_prefetch_addr = 23;
        cell_dram_id = 23;

        #10
        cell_dram_valid = 0;

        #1000

        $finish;
    end


endmodule
