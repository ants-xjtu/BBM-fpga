`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07/28/2025 12:08:06 AM
// Design Name: 
// Module Name: admission_C_4_tb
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


module admission_C_4_tb(

    );

    parameter PD_WIDTH = 128;
    parameter CELL_DATA_WIDTH = 2048;
    parameter CELL_SRAM_ADDR_WIDTH = 12;
    parameter HBM_BUCKET_ADDR_WIDTH = 20;
    parameter CELL_HBM_ADDR_WIDTH = 23;
    parameter CELL_WBUFFER_ADDR_WIDTH = 6;
    parameter CELL_GLOBAL_NUM_WIDTH = 20;
    parameter CELL_NUM_WIDTH = 6;
    parameter PKT_LEN_WIDTH = 16;
    parameter PORT_WIDTH = 4;
    parameter PORT_NUM = 4;
    parameter AXI_PORT_NUM = 4;
    parameter AXI_PORT_WIDTH = 4;
    parameter PD_ID_WIDTH = 18;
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

    parameter INVALID_CELL_ADDR = {CELL_SRAM_ADDR_WIDTH{1'b1}};

    reg clk;
    reg rst_n;

    reg [PD_ID_WIDTH-1:0] next_pd_id;
    wire alloc_id;

    reg [PD_WIDTH-1:0] pd_in;
    reg pd_valid_in;
    wire pd_rd;
    // PD out
    wire [PD_WIDTH-1:0] pd_out;
    wire pd_valid_out;
    wire pd_drop;
    wire [PORT_WIDTH-1:0] pd_port;
    // cell in
    reg [CELL_DATA_WIDTH-1:0] cell_in;
    reg cell_valid_in;
    wire cell_rd;
    // cell out
    wire [CELL_DATA_WIDTH-1:0] cell_write;
    wire cell_write_en;
    wire cell_write_location;
    wire [PORT_WIDTH-1:0] cell_write_port;
    wire [PD_ID_WIDTH-1:0] cell_write_pd_id;
    reg [CELL_SRAM_ADDR_WIDTH-1:0] cell_write_sram_addr;
    reg [HBM_BUCKET_ADDR_WIDTH-1:0] next_hbm_bucket_addr;
    wire [AXI_PORT_WIDTH-1:0] cell_write_dram_axi_port;
    wire [CELL_HBM_ADDR_WIDTH-1:0] cell_write_hbm_addr;
    wire alloc_bucket;
    reg [CELL_WBUFFER_ADDR_WIDTH-1:0] next_wbuffer_addr [0:AXI_PORT_NUM-1];
    // counters
    reg [CELL_SRAM_ADDR_WIDTH:0] free_sram_cells;
    reg [CELL_GLOBAL_NUM_WIDTH:0] pd_global_queue_len [0:PORT_NUM-1];
    reg pd_global_queue_full [0:PORT_NUM-1];
    reg [CELL_WBUFFER_ADDR_WIDTH:0] free_wbuffer_cells [0:AXI_PORT_NUM-1];

    // debug
    wire [2:0] d_state;

    reg [PORT_WIDTH-1:0] port_in;
    reg [PKT_LEN_WIDTH-1:0] pkt_len_in;
    reg [CELL_NUM_WIDTH-1:0] cell_num_in;

    assign pd_in = {port_in, pkt_len_in, cell_num_in};

    wire [CELL_NUM_WIDTH-1:0] cell_num_out = pd_out[CELL_NUM_WIDTH-1:CELL_NUM_START];
    wire [PKT_LEN_WIDTH-1:0] pkt_len_out = pd_out[PKT_LEN_START+PKT_LEN_WIDTH-1:PKT_LEN_START];
    wire [PORT_WIDTH-1:0] port_out = pd_out[PORT_START+PORT_WIDTH-1:PORT_START];
    wire [PD_ID_WIDTH-1:0] pd_id_out = pd_out[PD_ID_START+PD_ID_WIDTH-1:PD_ID_START];
    wire location_out = pd_out[LOCATION_START];

    wire [CELL_SRAM_ADDR_WIDTH-1:0] cell_sram_head_out = pd_out[SRAM_TAIL_START+CELL_SRAM_ADDR_WIDTH-1:SRAM_TAIL_START];
    wire [CELL_SRAM_ADDR_WIDTH-1:0] cell_sram_tail_out = pd_out[SRAM_HEAD_START+CELL_SRAM_ADDR_WIDTH-1:SRAM_HEAD_START];
    wire [HBM_BUCKET_ADDR_WIDTH-1:0] cell_hbm_addr_out = pd_out[HBM_ADDR_START+HBM_BUCKET_ADDR_WIDTH-1:HBM_ADDR_START];
    wire [CELL_WBUFFER_ADDR_WIDTH-1:0] cell_wbuffer_addr_out = pd_out[WBUFFER_ADDR_START+CELL_WBUFFER_ADDR_WIDTH-1:WBUFFER_ADDR_START];

    admission #(
        .PD_WIDTH(PD_WIDTH),
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .CELL_SRAM_ADDR_WIDTH(CELL_SRAM_ADDR_WIDTH),
        .HBM_BUCKET_ADDR_WIDTH(HBM_BUCKET_ADDR_WIDTH),
        .CELL_HBM_ADDR_WIDTH(CELL_HBM_ADDR_WIDTH),
        .CELL_WBUFFER_ADDR_WIDTH(CELL_WBUFFER_ADDR_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .CELL_GLOBAL_NUM_WIDTH(CELL_GLOBAL_NUM_WIDTH),
        .PKT_LEN_WIDTH(PKT_LEN_WIDTH),
        .PORT_WIDTH(PORT_WIDTH),
        .PORT_NUM(PORT_NUM),
        .AXI_PORT_NUM(AXI_PORT_NUM),
        .AXI_PORT_WIDTH(AXI_PORT_WIDTH),
        .PD_ID_WIDTH(PD_ID_WIDTH)
    ) admission_i (
        .clk(clk),
        .rst_n(rst_n),
        .next_pd_id(next_pd_id),
        .alloc_id(alloc_id),
        .pd_in(pd_in),
        .pd_valid_in(pd_valid_in),
        .pd_rd(pd_rd),
        .pd_out(pd_out),
        .pd_valid_out(pd_valid_out),
        .pd_drop(pd_drop),
        .pd_port(pd_port),
        .cell_in(cell_in),
        .cell_valid_in(cell_valid_in),
        .cell_rd(cell_rd),
        .cell_write(cell_write),
        .cell_write_en(cell_write_en),
        .cell_write_location(cell_write_location),
        .cell_write_port(cell_write_port),
        .cell_write_pd_id(cell_write_pd_id),
        .cell_write_sram_addr(cell_write_sram_addr),
        .next_hbm_bucket_addr(next_hbm_bucket_addr),
        .cell_write_hbm_addr(cell_write_hbm_addr),
        .alloc_bucket(alloc_bucket),
        .cell_write_dram_axi_port(cell_write_dram_axi_port),
        .next_wbuffer_addr(next_wbuffer_addr),
        .free_sram_cells(free_sram_cells),
        .pd_global_queue_len(pd_global_queue_len),
        .pd_global_queue_full(pd_global_queue_full),
        .free_wbuffer_cells(free_wbuffer_cells),
        .d_state(d_state)
    );

    always begin
        clk = 1'b1;
        #5;
        clk = 1'b0;
        #5;
    end

    integer i;
    initial begin
        rst_n = 0;
        pd_valid_in = 0;
        cell_valid_in = 0;
        for (i = 0; i < AXI_PORT_NUM; i++) begin
            free_wbuffer_cells[i] = 4;
            next_wbuffer_addr[i] = 0;
        end
        for (i = 0; i < PORT_NUM; i++) begin
            pd_global_queue_full[i] = 0;
        end
        next_pd_id = 0;
        next_hbm_bucket_addr = 0;

        #11;
        rst_n = 1;

        #10
        cell_in = {256{8'hA5}};
        cell_valid_in = 1;
        pd_valid_in = 1;
        pkt_len_in = 1024;
        cell_num_in = 4;
        port_in = 0;
        cell_write_sram_addr = 100;
        free_sram_cells = 12;

        #10
        port_in = 1;

        #10
        cell_write_sram_addr = 101;
        free_sram_cells -= 1; // 11

        #10
        cell_write_sram_addr = 102;
        free_sram_cells -= 1; //10

        #10
        cell_write_sram_addr = 103;
        free_sram_cells -= 1; // 9

        #10
        next_pd_id += 1; // 1
        cell_write_sram_addr = 104;
        free_sram_cells -= 1; // 8
        port_in = 2;

        #10
        cell_write_sram_addr = 200;
        free_sram_cells -= 1; // 7

        #10
        cell_write_sram_addr = 201;
        free_sram_cells -= 1; // 6

        #10
        cell_write_sram_addr = 202;
        free_sram_cells -= 1; // 5

        #10
        port_in = 3;
        next_pd_id += 1; // 2
        cell_write_sram_addr = 203;
        free_sram_cells -= 1; // 4

        #10
        cell_write_sram_addr = 204;
        free_sram_cells -= 1; // 3

        #10
        cell_write_sram_addr = 205;
        free_sram_cells -= 1; // 2

        #10
        cell_write_sram_addr = 206;
        free_sram_cells -= 1; // 1

        #10
        next_pd_id += 1; // 3
        port_in = 2;
        cell_write_sram_addr = 207;
        free_sram_cells -= 1; // 0

        #10
        free_wbuffer_cells[0] -= 1; // 3
        next_wbuffer_addr[0] += 1;

        #10
        free_wbuffer_cells[0] -= 1; // 2
        next_wbuffer_addr[0] += 1;

        #10
        free_wbuffer_cells[0] -= 1; // 1
        next_wbuffer_addr[0] += 1;

        #10
        free_wbuffer_cells[0] -= 1; // 0
        next_wbuffer_addr[0] += 1;
        next_pd_id += 1; // 4
        next_hbm_bucket_addr = 2;

        #10
        free_wbuffer_cells[2] -= 1; // 3
        next_wbuffer_addr[2] += 1;

        #10
        free_wbuffer_cells[2] -= 1; // 2
        next_wbuffer_addr[2] += 1;

        #10
        free_wbuffer_cells[2] -= 1; // 1
        next_wbuffer_addr[2] += 1;

        #10
        free_wbuffer_cells[2] -= 1; // 0
        next_wbuffer_addr[2] += 1;
        next_pd_id += 1; // 5
        next_hbm_bucket_addr = 4;
        port_in = 1;

        #40
        port_in = 0;

        #10
        free_sram_cells += 1; // 1

        #10
        free_sram_cells += 1; // 2

        #10
        free_sram_cells += 1; // 3

        #10
        free_sram_cells += 1; // 4
        port_in = 1;

        #10
        cell_write_sram_addr = 400;
        free_sram_cells -= 1; // 3
        free_wbuffer_cells[0] += 1; // 1

        #10
        cell_write_sram_addr = 401;
        free_sram_cells -= 1; // 2
        free_wbuffer_cells[0] += 1; // 2

        #10
        cell_write_sram_addr = 402;
        cell_valid_in = 0;
        free_sram_cells -= 1;// 1
        free_wbuffer_cells[0] += 1; // 3

        #10
        cell_write_sram_addr = 403;
        next_pd_id += 1; // 6
        free_sram_cells -= 1; // 0
        free_wbuffer_cells[0] += 1; // 4
        port_in = 3;

        #10
        cell_write_sram_addr = 500;
        free_wbuffer_cells[0] -= 1; // 3

        #10
        cell_write_sram_addr = 501;
        free_wbuffer_cells[0] -= 1; // 2

        #10
        cell_write_sram_addr = 502;
        free_wbuffer_cells[0] -= 1; // 1

        #10
        cell_write_sram_addr = 503;
        pd_valid_in = 0;
        next_pd_id += 1; // 7
        next_hbm_bucket_addr = 6;
        free_wbuffer_cells[0] -= 1; // 0

        #30
        cell_valid_in = 0;

    end

endmodule
