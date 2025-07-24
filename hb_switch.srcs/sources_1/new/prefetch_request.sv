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
    parameter PD_ID_WIDTH = 20,
    parameter CELL_ID_WIDTH = 64,
    parameter CELL_NUM_WIDTH = 10,
    parameter PKT_LEN_WIDTH = 14,
    parameter PORT_NUM_WIDTH = 4,
    localparam INTERLEAVE = 0,
    localparam PARALLEL = 1,
    parameter ADDR_MAP = INTERLEAVE,
    parameter TCQ = 1
)(
    // clk and reset
    input clk,
    input rst_n,
    // PD in
    input [PD_WIDTH-1:0] PD_in,
    input PD_valid_in,
    output reg PD_rd, // whether to read next PD
    // PD out
    output reg [PD_WIDTH-1:0] PD_out,
    output reg PD_valid_out,
    output reg PD_port,
    // read request out
    output [CELL_SRAM_ADDR_WIDTH-1:0] cell_sram_read_addr,
    output [CELL_HBM_ADDR_WIDTH-1:0] cell_hbm_read_addr,
    output [CELL_WBUFFER_ADDR_WIDTH-1:0] cell_wbuffer_addr,
    output reg cell_read,
    output [CELL_SRAM_ADDR_WIDTH-1:0] cell_write_addr,
    output [CELL_ID_WIDTH-1:0] cell_id,
    output reg location,
    output [PD_ID_WIDTH-1:0] PD_id,
    // memery alloc port
    input [CELL_SRAM_ADDR_WIDTH-1:0] next_write_addr, // next cell write addr of prefetch buffer
    input [CELL_SRAM_ADDR_WIDTH-1:0] next_read_addr, // next cell read addr of on-chip shared buffer
    output reg alloc // whether allocate one cell room
    );

    parameter IDLE = 2'b00;
    parameter PD_FIRST = 2'b01;
    parameter PD_LAST = 2'b10;
    parameter PD_MID = 2'b11;

    parameter CELL_NUM_START = 0;
    parameter PKT_LEN_START = CELL_NUM_START + CELL_NUM_WIDTH;
    parameter PORT_START = PKT_LEN_START + PKT_LEN_WIDTH;
    parameter PD_ID_START = PORT_START + PORT_NUM_WIDTH;
    parameter LOCATION_START = PD_ID_START + PD_ID_WIDTH;

    parameter SRAM_TAIL_START = LOCATION_START + 1;
    parameter SRAM_HEAD_START = SRAM_TAIL_START + CELL_SRAM_ADDR_WIDTH;

    parameter HBM_ADDR_START = LOCATION_START + 1;
    parameter WBUFFER_ADDR_START = HBM_ADDR_START + HBM_BUCKET_ADDR_WIDTH;

    reg [CELL_ID_WIDTH-1:0] id_gen; // id generator
    reg [1:0] state;
    reg [PD_WIDTH-1:0] PD; // registered PD 
    reg [CELL_NUM_WIDTH-1:0] cnt;

    wire [CELL_NUM_WIDTH-1:0] cell_num = PD[CELL_NUM_WIDTH-1:CELL_NUM_START];
    wire [PKT_LEN_WIDTH-1:0] pkt_len = PD[PKT_LEN_START+PKT_LEN_WIDTH-1:PKT_LEN_START];
    wire [PORT_NUM_WIDTH-1:0] port = PD[PORT_START+PORT_NUM_WIDTH-1:PORT_START];
    wire [PD_ID_WIDTH-1:0] pd_id = PD[PD_ID_START+PD_ID_WIDTH-1:PD_ID_START];

    wire [CELL_SRAM_ADDR_WIDTH-1:0] cell_sram_tail = PD[SRAM_TAIL_START+CELL_SRAM_ADDR_WIDTH-1:SRAM_TAIL_START];
    wire [CELL_SRAM_ADDR_WIDTH-1:0] cell_sram_head = PD[SRAM_HEAD_START+CELL_SRAM_ADDR_WIDTH-1:SRAM_HEAD_START];

    wire [HBM_BUCKET_ADDR_WIDTH-1:0] hbm_bucket_addr = PD[HBM_ADDR_START+HBM_BUCKET_ADDR_WIDTH-1:HBM_ADDR_START];
    wire [CELL_WBUFFER_ADDR_WIDTH-1:0] wbuffer_addr = PD[WBUFFER_ADDR_START+CELL_WBUFFER_ADDR_WIDTH-1:WBUFFER_ADDR_START];

    reg [CELL_SRAM_ADDR_WIDTH-1:0] cell_write_head;
    reg [CELL_SRAM_ADDR_WIDTH-1:0] cell_write_tail;

    assign cell_sram_read_addr = (state == PD_FIRST) ? cell_sram_head : next_read_addr;
    assign cell_hbm_read_addr = (ADDR_MAP == INTERLEAVE) ? 
        {hbm_bucket_addr[HBM_BUCKET_ADDR_WIDTH-1:2], cnt, 3'b000} : {hbm_bucket_addr, cnt, 1'b0};
    assign cell_wbuffer_addr = wbuffer_addr + cnt;
    assign cell_id = id_gen;
    assign cell_write_addr = next_write_addr;
    assign PD_id = pd_id;

    always @(posedge clk) begin
        if (~rst_n) begin
            id_gen <= #TCQ 0;
            state <= #TCQ IDLE;
            PD_rd <= #TCQ 1;
            cell_read <= #TCQ 0;
            cnt <= #TCQ 0;
            PD_valid_out <= #TCQ 0;
        end
        else begin
            PD_valid_out <= #TCQ 0;
            case (state) 
                IDLE: begin
                    if (PD_valid_in) begin
                        state <= #TCQ PD_FIRST;
                        alloc <= #TCQ 1;
                        PD <= #TCQ PD_in;
                        cell_read <= #TCQ 1;
                        id_gen <= #TCQ id_gen + 1;
                        cnt <= #TCQ 1;
                        location <= #TCQ PD_in[LOCATION_START];
                        if (PD_in[CELL_NUM_START + CELL_NUM_WIDTH - 1:0] == 1) begin
                            PD_rd <= #TCQ 1;
                        end
                        else begin
                            PD_rd <= #TCQ 0;
                        end
                    end
                end
                PD_FIRST: begin
                    cnt <= #TCQ cnt + 1;
                    cell_write_head <= #TCQ next_write_addr; // update head address
                    state <= #TCQ PD_MID;
                    if (cell_num == 2) begin
                        location <= #TCQ PD[LOCATION_START];
                        state <= #TCQ PD_LAST;
                        PD_rd <= #TCQ 1;
                        id_gen <= #TCQ id_gen + 1;
                    end
                    else if (cell_num > 2) begin
                        location <= #TCQ PD[LOCATION_START];
                        state <= #TCQ PD_MID;
                        id_gen <= #TCQ id_gen + 1;
                    end
                    else begin
                        // cell_write_tail <= #TCQ next_write_addr;
                        PD_valid_out <= #TCQ 1;
                        PD_port <= #TCQ port;
                        PD_out <= #TCQ {next_write_addr, next_write_addr, port, pkt_len, cell_num};
                        if (PD_valid_in) begin
                            state <= #TCQ PD_FIRST;
                            PD <= #TCQ PD_in;
                            cnt <= #TCQ 1;
                            id_gen <= #TCQ id_gen + 1;
                            PD_rd <= #TCQ 0;
                            location <= #TCQ PD_in[LOCATION_START];
                        end
                        else begin
                            state <= #TCQ IDLE;
                            cell_read <= #TCQ 0;
                            alloc <= #TCQ 0;
                            cnt <= #TCQ 0;
                        end
                    end                                    
                end
                PD_MID: begin
                    location <= #TCQ PD[LOCATION_START];
                    cnt <= #TCQ cnt + 1;
                    id_gen <= #TCQ id_gen + 1;
                    if (cnt == cell_num - 1) begin
                        state <= #TCQ PD_LAST;
                        PD_rd <= #TCQ 1;
                    end
                end
                PD_LAST: begin
                    // cell_write_tail <= #TCQ next_write_addr; // update tail address
                    PD_valid_out <= #TCQ 1;
                    PD_port <= #TCQ port;
                    PD_out <= #TCQ {cell_write_head, next_write_addr, port, pkt_len, cell_num};
                    if (PD_valid_in) begin
                        location <= #TCQ PD_in[LOCATION_START];
                        state <= #TCQ PD_FIRST;
                        PD <= #TCQ PD_in;
                        cnt <= #TCQ 1;
                        id_gen <= #TCQ id_gen + 1;
                        PD_rd <= #TCQ 0;
                    end
                    else begin
                        state <= #TCQ IDLE;
                        cell_read <= #TCQ 0;
                        alloc <= #TCQ 0;
                        cnt <= #TCQ 0;
                    end
                end
            endcase
        end
    end
endmodule
