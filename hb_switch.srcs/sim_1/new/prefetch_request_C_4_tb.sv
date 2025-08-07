`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07/26/2025 01:47:37 PM
// Design Name: 
// Module Name: prefetch_request_C_4_tb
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


module prefetch_request_C_4_tb(

    );

    parameter PD_WIDTH = 128;
    parameter CELL_SRAM_ADDR_WIDTH = 12;
    parameter CELL_HBM_ADDR_WIDTH = 23;
    parameter HBM_BUCKET_ADDR_WIDTH = 20;
    parameter CELL_WBUFFER_ADDR_WIDTH = 6;
    parameter CELL_PREFETCH_ADDR_WIDTH = 8;
    parameter PD_ID_WIDTH = 18;
    parameter CELL_ID_WIDTH = 64;
    parameter CELL_NUM_WIDTH = 6;
    parameter PKT_LEN_WIDTH = 14;
    parameter PORT_WIDTH = 4;
    parameter AXI_PORT_WIDTH = 4;

    localparam INTERLEAVE = 0;
    localparam PARALLEL = 1;
    parameter ADDR_MAP = INTERLEAVE;

    parameter CELL_NUM_START = 0;
    parameter PKT_LEN_START = CELL_NUM_START + CELL_NUM_WIDTH;
    parameter PORT_START = PKT_LEN_START + PKT_LEN_WIDTH;
    parameter PD_ID_START = PORT_START + PORT_WIDTH;
    parameter LOCATION_START = PD_ID_START + PD_ID_WIDTH;

    parameter SRAM_TAIL_START = LOCATION_START + 1;
    parameter SRAM_HEAD_START = SRAM_TAIL_START + CELL_SRAM_ADDR_WIDTH;

    parameter HBM_ADDR_START = LOCATION_START + 1;
    parameter WBUFFER_ADDR_START = HBM_ADDR_START + HBM_BUCKET_ADDR_WIDTH;

    parameter PREFETCH_TAIL_START = PD_ID_START + PD_ID_WIDTH;
    parameter PREFETCH_HEAD_START = PREFETCH_TAIL_START + CELL_PREFETCH_ADDR_WIDTH;

    // location
    parameter SRAM = 1'b0;
    parameter DRAM = 1'b1;

    reg clk;
    reg rst_n;

    reg pd_valid_in;
    reg [PD_WIDTH-1:0] pd_in;
    wire pd_rd;

    wire [PD_WIDTH-1:0] pd_out;
    wire pd_valid_out;
    wire [PORT_WIDTH-1:0] pd_port;

    wire free_bucket;
    wire [HBM_BUCKET_ADDR_WIDTH-1:0] return_hbm_bucket_addr;

    wire [CELL_PREFETCH_ADDR_WIDTH-1:0] cell_read_prefetch_addr;
    wire [CELL_SRAM_ADDR_WIDTH-1:0] cell_read_sram_addr;
    wire [CELL_HBM_ADDR_WIDTH-1:0] cell_read_dram_addr;
    wire [CELL_WBUFFER_ADDR_WIDTH-1:0] cell_read_wbuffer_addr;
    wire cell_read_en;
    wire [CELL_ID_WIDTH-1:0] cell_read_id;
    wire [PD_ID_WIDTH-1:0] cell_read_pd_id;
    wire [AXI_PORT_WIDTH-1:0] cell_read_dram_axi_port;
    wire [PORT_WIDTH-1:0] cell_read_port;
    wire cell_read_location;

    reg [CELL_SRAM_ADDR_WIDTH-1:0] next_cell_sram_addr;
    reg [CELL_PREFETCH_ADDR_WIDTH-1:0] next_cell_prefetch_addr;
    wire alloc_prefetch;

    reg [PKT_LEN_WIDTH-1:0] pkt_len_in;
    reg [CELL_NUM_WIDTH-1:0] cell_num_in; 
    reg [PORT_WIDTH-1:0] port_in;
    reg [PD_ID_WIDTH-1:0] pd_id_in;
    reg location_in;

    reg [CELL_SRAM_ADDR_WIDTH-1:0] cell_sram_head_in;
    reg [CELL_SRAM_ADDR_WIDTH-1:0] cell_sram_tail_in;
    reg [HBM_BUCKET_ADDR_WIDTH-1:0] cell_hbm_addr_in;
    reg [CELL_WBUFFER_ADDR_WIDTH-1:0] cell_wbuffer_addr_in;
    
    always @(*) begin
        if (location_in == SRAM) begin
            pd_in = {cell_sram_head_in, cell_sram_tail_in, location_in, pd_id_in, port_in, pkt_len_in, cell_num_in};
        end
        else begin
            pd_in = {cell_wbuffer_addr_in, cell_hbm_addr_in, location_in, pd_id_in, port_in, pkt_len_in, cell_num_in};
        end
    end

    wire [CELL_NUM_WIDTH-1:0] cell_num_out = pd_out[CELL_NUM_WIDTH-1:CELL_NUM_START];
    wire [PKT_LEN_WIDTH-1:0] pkt_len_out = pd_out[PKT_LEN_START+PKT_LEN_WIDTH-1:PKT_LEN_START];
    wire [PORT_WIDTH-1:0] port_out = pd_out[PORT_START+PORT_WIDTH-1:PORT_START];
    wire [PD_ID_WIDTH-1:0] pd_id_out = pd_out[PD_ID_START+PD_ID_WIDTH-1:PD_ID_START];

    wire [CELL_PREFETCH_ADDR_WIDTH-1:0] cell_prefetch_tail_out = pd_out[PREFETCH_TAIL_START+CELL_PREFETCH_ADDR_WIDTH-1:PREFETCH_TAIL_START];
    wire [CELL_PREFETCH_ADDR_WIDTH-1:0] cell_prefetch_head_out = pd_out[PREFETCH_HEAD_START+CELL_PREFETCH_ADDR_WIDTH-1:PREFETCH_HEAD_START];

    prefetch_request #(
        .PD_WIDTH(PD_WIDTH),
        .CELL_SRAM_ADDR_WIDTH(CELL_SRAM_ADDR_WIDTH),
        .HBM_BUCKET_ADDR_WIDTH(HBM_BUCKET_ADDR_WIDTH),
        .CELL_HBM_ADDR_WIDTH(CELL_HBM_ADDR_WIDTH),
        .CELL_WBUFFER_ADDR_WIDTH(CELL_WBUFFER_ADDR_WIDTH),
        .CELL_PREFETCH_ADDR_WIDTH(CELL_PREFETCH_ADDR_WIDTH),
        .PD_ID_WIDTH(PD_ID_WIDTH),
        .CELL_ID_WIDTH(CELL_ID_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .PKT_LEN_WIDTH(PKT_LEN_WIDTH),
        .PORT_WIDTH(PORT_WIDTH),
        .AXI_PORT_WIDTH(AXI_PORT_WIDTH),
        .ADDR_MAP(ADDR_MAP)
    ) prefetch_request_i (
        .clk(clk),
        .rst_n(rst_n),
        .pd_in(pd_in),
        .pd_valid_in(pd_valid_in),
        .pd_rd(pd_rd),
        .pd_out(pd_out),
        .pd_valid_out(pd_valid_out),
        .pd_port(pd_port),
        .free_bucket(free_bucket),
        .return_hbm_bucket_addr(return_hbm_bucket_addr),
        .cell_read_sram_addr(cell_read_sram_addr),
        .cell_read_dram_addr(cell_read_dram_addr),
        .cell_read_wbuffer_addr(cell_read_wbuffer_addr),
        .cell_read_en(cell_read_en),
        .cell_read_prefetch_addr(cell_read_prefetch_addr),
        .cell_read_id(cell_read_id),
        .cell_read_location(cell_read_location),
        .cell_read_pd_id(cell_read_pd_id),
        .cell_read_port(cell_read_port),
        .cell_read_dram_axi_port(cell_read_dram_axi_port),
        .next_cell_prefetch_addr(next_cell_prefetch_addr),
        .next_cell_sram_addr(next_cell_sram_addr),
        .alloc_prefetch(alloc_prefetch)
    );

    always begin
        clk = 1'b1;
        #5;
        clk = 1'b0;
        #5;
    end

    initial begin
        rst_n = 0;
        #11
        // first pd
        rst_n = 1;

        #10
        pd_valid_in = 1;
        cell_num_in = 4;
        pkt_len_in = 1024;
        port_in = 2;
        pd_id_in = 1000;
        cell_sram_head_in = 0;
        cell_sram_tail_in = 3;
        location_in = SRAM;
        next_cell_prefetch_addr = 100;
        #10
        pd_valid_in = 0;
        #10;
        next_cell_prefetch_addr = 101;
        next_cell_sram_addr = 1;
        #10;
        next_cell_prefetch_addr = 102;
        next_cell_sram_addr = 2;
        #10;
        next_cell_prefetch_addr = 103;
        next_cell_sram_addr = 3;
        #10;
        next_cell_prefetch_addr = 104;
        
        // second and third pd
        #30;
        pd_valid_in = 1;
        port_in = 3;
        pd_id_in = pd_id_in + 1;
        cell_hbm_addr_in = 1025;
        cell_wbuffer_addr_in = 10;
        location_in = DRAM;
        #10;
        port_in = 1;
        pd_id_in = pd_id_in + 1;
        cell_sram_head_in = 8;
        cell_sram_tail_in = 11;
        location_in = SRAM;
        #10;
        next_cell_prefetch_addr = 105;
        #10;
        next_cell_prefetch_addr = 106;
        #10;
        next_cell_prefetch_addr = 107;
        #10;
        pd_valid_in = 0;
        next_cell_prefetch_addr = 200;
        #10
        next_cell_prefetch_addr = 201;
        next_cell_sram_addr = 9;
        #10
        next_cell_prefetch_addr = 202;
        next_cell_sram_addr = 10;
        #10
        next_cell_prefetch_addr = 203;
        next_cell_sram_addr = 11;
        #11
        next_cell_prefetch_addr = 204;

    end

endmodule
