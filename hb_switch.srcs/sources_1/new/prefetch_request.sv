`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07/24/2025 09:42:59 PM
// Design Name: 
// Module Name: prefetch_request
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


module prefetch_request #(
    parameter PD_WIDTH = 128,
    parameter CELL_SRAM_ADDR_WIDTH = 12,
    parameter HBM_BUCKET_ADDR_WIDTH = 20,
    parameter CELL_HBM_ADDR_WIDTH = 23,
    parameter CELL_WBUFFER_ADDR_WIDTH = 6,
    parameter CELL_PREFETCH_ADDR_WIDTH = 8,
    parameter PD_ID_WIDTH = 20,
    parameter CELL_ID_WIDTH = 64,
    parameter CELL_NUM_WIDTH = 10,
    parameter PKT_LEN_WIDTH = 14,
    parameter PORT_WIDTH = 4,
    parameter AXI_PORT_WIDTH = 4,
    localparam INTERLEAVE = 0,
    localparam PARALLEL = 1,
    parameter ADDR_MAP = INTERLEAVE,
    parameter TCQ = 1
)(
    // clk and reset
    input clk,
    input rst_n,
    // PD in
    input [PD_WIDTH-1:0] pd_in,
    input pd_valid_in,
    output reg pd_rd, // whether to read next PD
    // PD out
    output reg [PD_WIDTH-1:0] pd_out,
    output reg pd_valid_out,
    output reg [PORT_WIDTH-1:0] pd_port,
    output reg free_bucket,
    output reg [HBM_BUCKET_ADDR_WIDTH-1:0] return_hbm_bucket_addr,
    // read request out
    output [CELL_SRAM_ADDR_WIDTH-1:0] cell_read_sram_addr,
    output [CELL_HBM_ADDR_WIDTH-1:0] cell_read_dram_addr,
    output [CELL_WBUFFER_ADDR_WIDTH-1:0] cell_read_wbuffer_addr,
    output reg cell_read_en,
    output [CELL_PREFETCH_ADDR_WIDTH-1:0] cell_read_prefetch_addr,
    output reg [CELL_ID_WIDTH-1:0] cell_read_id,
    output cell_read_location,
    output [PD_ID_WIDTH-1:0] cell_read_pd_id,
    output reg [AXI_PORT_WIDTH-1:0] cell_read_dram_axi_port,
    // memery alloc port
    input [CELL_PREFETCH_ADDR_WIDTH-1:0] next_cell_prefetch_addr, // next cell write addr of prefetch buffer
    input [CELL_SRAM_ADDR_WIDTH-1:0] next_cell_sram_addr, // next cell read addr of on-chip shared buffer
    output reg alloc_prefetch // whether allocate one cell room
    );

    parameter IDLE = 2'b00;
    parameter PD_FIRST = 2'b01;
    parameter PD_LAST = 2'b10;
    parameter PD_MID = 2'b11;

    parameter CELL_NUM_START = 0;
    parameter PKT_LEN_START = CELL_NUM_START + CELL_NUM_WIDTH;
    parameter PORT_START = PKT_LEN_START + PKT_LEN_WIDTH;
    parameter PD_ID_START = PORT_START + PORT_WIDTH;
    parameter LOCATION_START = PD_ID_START + PD_ID_WIDTH;

    parameter SRAM_TAIL_START = LOCATION_START + 1;
    parameter SRAM_HEAD_START = SRAM_TAIL_START + CELL_SRAM_ADDR_WIDTH;

    parameter HBM_ADDR_START = LOCATION_START + 1;
    parameter WBUFFER_ADDR_START = HBM_ADDR_START + HBM_BUCKET_ADDR_WIDTH;

    reg [CELL_ID_WIDTH-1:0] cell_id_gen; // id generator
    reg [1:0] state;
    reg [PD_WIDTH-1:0] pd; // registered PD 
    reg [CELL_NUM_WIDTH-1:0] cell_cnt;
    reg [1:0] cell_num_in_bucket;

    wire [CELL_NUM_WIDTH-1:0] cell_num = pd[CELL_NUM_WIDTH-1:CELL_NUM_START];
    wire [PKT_LEN_WIDTH-1:0] pkt_len = pd[PKT_LEN_START+PKT_LEN_WIDTH-1:PKT_LEN_START];
    wire [PORT_WIDTH-1:0] port = pd[PORT_START+PORT_WIDTH-1:PORT_START];
    wire [PD_ID_WIDTH-1:0] pd_id = pd[PD_ID_START+PD_ID_WIDTH-1:PD_ID_START];
    wire location = pd[LOCATION_START];

    wire [CELL_SRAM_ADDR_WIDTH-1:0] cell_sram_tail = pd[SRAM_TAIL_START+CELL_SRAM_ADDR_WIDTH-1:SRAM_TAIL_START];
    wire [CELL_SRAM_ADDR_WIDTH-1:0] cell_sram_head = pd[SRAM_HEAD_START+CELL_SRAM_ADDR_WIDTH-1:SRAM_HEAD_START];

    wire [HBM_BUCKET_ADDR_WIDTH-1:0] hbm_bucket_addr = pd[HBM_ADDR_START+HBM_BUCKET_ADDR_WIDTH-1:HBM_ADDR_START];
    wire [CELL_WBUFFER_ADDR_WIDTH-1:0] wbuffer_addr = pd[WBUFFER_ADDR_START+CELL_WBUFFER_ADDR_WIDTH-1:WBUFFER_ADDR_START];

    reg [CELL_SRAM_ADDR_WIDTH-1:0] cell_prefetch_head;
    reg [CELL_SRAM_ADDR_WIDTH-1:0] cell_prefetch_tail;

    // output logic
    assign cell_read_sram_addr = (state == PD_FIRST) ? cell_sram_head : next_cell_sram_addr;
    assign cell_read_dram_addr = (ADDR_MAP == INTERLEAVE) ? 
        {hbm_bucket_addr[HBM_BUCKET_ADDR_WIDTH-1:2], cell_num_in_bucket, 3'b000} 
        : {hbm_bucket_addr, cell_num_in_bucket, 1'b0};
    assign cell_read_wbuffer_addr = wbuffer_addr + cell_num_in_bucket;
    assign cell_read_prefetch_addr = next_cell_prefetch_addr;
    assign cell_read_pd_id = pd_id;
    assign cell_read_location = location;

    always @(*) begin
        if (ADDR_MAP == INTERLEAVE) begin
            cell_read_dram_axi_port = hbm_bucket_addr[1:0];
        end
        else begin
            cell_read_dram_axi_port = 0;
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            cell_id_gen <= #TCQ 0;
            state <= #TCQ IDLE;
            pd_rd <= #TCQ 1;
            cell_read_en <= #TCQ 0;
            cell_cnt <= #TCQ 0;
            pd_valid_out <= #TCQ 0;
            cell_num_in_bucket <= #TCQ 0;
            free_bucket <= #TCQ 0;
            return_hbm_bucket_addr <= #TCQ 0;
        end
        else begin
            pd_valid_out <= #TCQ 0;
            free_bucket <= #TCQ 0;
            case (state) 
                IDLE: begin
                    if (pd_valid_in) begin
                        state <= #TCQ PD_FIRST;
                        alloc_prefetch <= #TCQ 1;
                        pd <= #TCQ pd_in;
                        cell_read_en <= #TCQ 1;
                        cell_read_id <= #TCQ cell_id_gen;
                        cell_id_gen <= #TCQ cell_id_gen + 1;
                        cell_cnt <= #TCQ 1;
                        if (pd_in[CELL_NUM_START + CELL_NUM_WIDTH - 1:0] == 1) begin
                            pd_rd <= #TCQ 1;
                        end
                        else begin
                            pd_rd <= #TCQ 0;
                        end
                    end
                end
                PD_FIRST: begin
                    cell_cnt <= #TCQ cell_cnt + 1;
                    cell_prefetch_head <= #TCQ next_cell_prefetch_addr; // update head address
                    state <= #TCQ PD_MID;
                    if (cell_num == 2) begin
                        cell_num_in_bucket <= #TCQ cell_num_in_bucket + 1;
                        state <= #TCQ PD_LAST;
                        pd_rd <= #TCQ 1;
                        cell_read_id <= #TCQ cell_id_gen;
                        cell_id_gen <= #TCQ cell_id_gen + 1;
                    end
                    else if (cell_num > 2) begin
                        cell_num_in_bucket <= #TCQ cell_num_in_bucket + 1;
                        state <= #TCQ PD_MID;
                        cell_read_id <= #TCQ cell_id_gen;
                        cell_id_gen <= #TCQ cell_id_gen + 1;
                    end
                    else begin
                        cell_prefetch_tail <= #TCQ next_cell_prefetch_addr;
                        pd_port <= #TCQ port;
                        pd_out <= #TCQ {next_cell_prefetch_addr, next_cell_prefetch_addr, pd_id, port, pkt_len, cell_num};
                        pd_valid_out <= #TCQ 1;
                        if (pd_valid_in) begin
                            state <= #TCQ PD_FIRST;
                            pd <= #TCQ pd_in;
                            cell_cnt <= #TCQ 1;
                            cell_id_gen <= #TCQ cell_id_gen + 1;
                            if (pd_in[CELL_NUM_START + CELL_NUM_WIDTH - 1:0] == 1) begin
                                pd_rd <= #TCQ 1;
                            end
                            else begin
                                pd_rd <= #TCQ 0;
                            end
                        end
                        else begin
                            state <= #TCQ IDLE;
                            cell_read_en <= #TCQ 0;
                            alloc_prefetch <= #TCQ 0;
                            cell_cnt <= #TCQ 0;
                        end
                    end                                    
                end
                PD_MID: begin
                    cell_num_in_bucket <= #TCQ cell_num_in_bucket + 1;
                    cell_cnt <= #TCQ cell_cnt + 1;
                    cell_read_id <= #TCQ cell_id_gen;
                    cell_id_gen <= #TCQ cell_id_gen + 1;
                    if (cell_cnt == cell_num - 1) begin
                        state <= #TCQ PD_LAST;
                        pd_rd <= #TCQ 1;
                    end
                end
                PD_LAST: begin
                    if (location == 1) begin
                        free_bucket <= #TCQ 1;
                        return_hbm_bucket_addr <= #TCQ hbm_bucket_addr;   
                    end
                    cell_num_in_bucket <= #TCQ cell_num_in_bucket + 1;
                    cell_prefetch_tail <= #TCQ next_cell_prefetch_addr; // update tail address
                    pd_valid_out <= #TCQ 1;
                    pd_port <= #TCQ port;
                    pd_out <= #TCQ {cell_prefetch_head, next_cell_prefetch_addr, pd_id, port, pkt_len, cell_num};
                    if (pd_valid_in) begin
                        state <= #TCQ PD_FIRST;
                        pd <= #TCQ pd_in;
                        cell_cnt <= #TCQ 1;
                        cell_id_gen <= #TCQ cell_id_gen + 1;
                        cell_read_id <= #TCQ cell_id_gen;
                        alloc_prefetch <= #TCQ 1;
                        cell_read_en <= #TCQ 1;
                        if (pd_in[CELL_NUM_START + CELL_NUM_WIDTH - 1:0] == 1) begin
                            pd_rd <= #TCQ 1;
                        end
                        else begin
                            pd_rd <= #TCQ 0;
                        end
                    end
                    else begin
                        state <= #TCQ IDLE;
                        cell_read_en <= #TCQ 0;
                        alloc_prefetch <= #TCQ 0;
                        cell_cnt <= #TCQ 0;
                    end
                end
            endcase
        end
    end
endmodule
