`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07/12/2025 01:00:55 PM
// Design Name: 
// Module Name: admission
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


module admission #(
    parameter PD_WIDTH = 128,
    parameter CELL_DATA_WIDTH = 2048,
    parameter SRAM_ADDR_WIDTH = 12,
    parameter HBM_BUCKET_ADDR_WIDTH = 20,
    parameter HBM_CELL_ADDR_WIDTH = 23,
    parameter WBUFFER_ADDR_WIDTH = 8,
    parameter CELL_NUM_WIDTH = 6,
    parameter PKT_LEN_WIDTH = 16,
    parameter PORT_NUM_WIDTH = 4,
    parameter PORT_NUM = 4,
    parameter CHANNEL_NUM = 4,
    parameter CHANNEL_NUM_WIDTH = 4,
    parameter PD_ID_WIDTH = 20,
    localparam INTERLEAVE = 0,
    localparam PARALLEL = 1,
    parameter ADDR_MAP = INTERLEAVE,
    parameter TCQ = 1
)(
    input clk,
    input rst_n,
    // PD ID
    input [PD_ID_WIDTH-1:0] next_PD_ID,
    output reg alloc_ID,
    // PD in
    input [PD_WIDTH-1:0] PD_in,
    input PD_valid_in,
    output reg PD_rd,
    // PD out
    output reg [PD_WIDTH-1:0] PD_out,
    output reg PD_valid_out,
    output reg PD_drop,
    output reg PD_port,
    // cell in
    input [CELL_DATA_WIDTH-1:0] cell_in,
    input cell_valid_in,
    // cell out
    output [CELL_DATA_WIDTH-1:0] cell_out,
    output reg cell_write,
    output reg to_hbm,
    output reg cell_read,
    output reg [PORT_NUM_WIDTH-1:0] cell_port,
    input [SRAM_ADDR_WIDTH-1:0] cell_write_addr,
    input [HBM_BUCKET_ADDR_WIDTH-1:0] hbm_bucket_addr,
    output reg [HBM_CELL_ADDR_WIDTH-1:0] hbm_cell_addr,
    output reg alloc_bucket,
    input [WBUFFER_ADDR_WIDTH-1:0] wbuffer_addr [0:CHANNEL_NUM-1],
    // counters
    input [SRAM_ADDR_WIDTH-1:0] free_sram_cells,
    input [SRAM_ADDR_WIDTH-1:0] queue_len [0:PORT_NUM-1],
    input pd_queue_full [0:PORT_NUM-1],
    input [WBUFFER_ADDR_WIDTH-1:0] free_wbuffer_cells [0:CHANNEL_NUM-1]
    );

    parameter CELL_NUM_START = 0;
    parameter PKT_LEN_START = CELL_NUM_START + CELL_NUM_WIDTH;
    parameter PORT_START = PKT_LEN_START + PKT_LEN_WIDTH;
    parameter PD_ID_START = PORT_START + PORT_NUM_WIDTH;
    parameter LOCATION_START = PD_ID_START + PD_ID_WIDTH;

    parameter SRAM_TAIL_START = LOCATION_START + 1;
    parameter SRAM_HEAD_START = SRAM_TAIL_START + SRAM_ADDR_WIDTH;

    parameter HBM_ADDR_START = LOCATION_START + 1;
    parameter WBUFFER_ADDR_START = HBM_ADDR_START + HBM_BUCKET_ADDR_WIDTH;

    parameter IDLE = 3'b000;
    parameter PD_FIRST = 3'b001;
    parameter PD_MID = 3'b010;
    parameter PD_LAST = 3'b011;
    parameter PD_DROP = 3'b100;
    parameter PD_DROP_LAST = 3'b101;

    reg [PD_WIDTH-1:0] PD;
    reg [2:0] state;

    wire [CELL_NUM_WIDTH-1:0] cell_num = PD[CELL_NUM_WIDTH-1:CELL_NUM_START];
    wire [PKT_LEN_WIDTH-1:0] pkt_len = PD[PKT_LEN_START+PKT_LEN_WIDTH-1:PKT_LEN_START];
    // wire [SRAM_ADDR_WIDTH-1:0] cell_read_tail = PD[CELL_TAIL_START+SRAM_ADDR_WIDTH-1:CELL_TAIL_START];
    // wire [SRAM_ADDR_WIDTH-1:0] cell_read_head = PD[CELL_HEAD_START+SRAM_ADDR_WIDTH-1:CELL_HEAD_START];
    wire [PORT_NUM_WIDTH-1:0] port = PD[PORT_START+PORT_NUM_WIDTH-1:PORT_START];

    reg [SRAM_ADDR_WIDTH-1:0] cell_write_tail;
    reg [SRAM_ADDR_WIDTH-1:0] cell_write_head;
    reg location;
    reg [CELL_NUM_WIDTH-1:0] cnt;

    reg [HBM_BUCKET_ADDR_WIDTH-1:0] hbm_addr_head;
    reg [WBUFFER_ADDR_WIDTH-1:0] wbuffer_addr_head; 
    reg [CHANNEL_NUM_WIDTH-1:0] ch;

    assign cell_out = cell_in;

    always @(*) begin
        if (ADDR_MAP == INTERLEAVE) begin
            ch = hbm_bucket_addr[1:0];
        end
        else begin
            ch = 0;
        end
    end

    integer i;
    always @(posedge clk) begin
        if (~rst_n) begin
            state <= #TCQ IDLE;
            PD_rd <= #TCQ 1;
            PD_drop <= #TCQ 0;
            cell_write <= #TCQ 0;
            cell_port <= #TCQ 0;
            cnt <= #TCQ 0;
            cell_read <= #TCQ 1;
            PD_valid_out <= #TCQ 0; 
            alloc_ID <= #TCQ 0;
            to_hbm <= #TCQ 0;
            alloc_bucket <= #TCQ 0;
        end
        else begin
            cell_read <= #TCQ 1;
            PD_valid_out <= #TCQ 0;
            PD_drop <= #TCQ 0;
            to_hbm <= #TCQ 0;
            alloc_ID <= #TCQ 0;
            alloc_bucket <= #TCQ 0;
            case (state)
                IDLE: begin
                    if (PD_valid_in) begin
                        if ((free_sram_cells > PD_in[CELL_NUM_START+CELL_NUM_WIDTH-1:CELL_NUM_START]) 
                        && (pd_queue_full[port] == 0)) begin
                            // to sram
                            location <= #TCQ 0;
                            state <= #TCQ PD_FIRST;
                            cell_write <= #TCQ 1;
                            alloc_ID <= #TCQ 1;
                            cnt <= #TCQ 1;
                            PD <= #TCQ PD_in;
                            cell_port <= #TCQ PD_in[PORT_START+PORT_NUM_WIDTH-1:PORT_START];
                            if (PD_in[CELL_NUM_START+CELL_NUM_WIDTH-1:CELL_NUM_START] == 1) begin
                                PD_rd <= #TCQ 1;
                            end
                            else begin
                                PD_rd <= #TCQ 0;
                            end
                        end
                        else if ((free_wbuffer_cells[ch] > cell_num) && (pd_queue_full[port] == 0)) begin
                            // to dram
                            location <= #TCQ 1;
                            state <= #TCQ PD_FIRST;
                            hbm_cell_addr <= #TCQ {hbm_bucket_addr, cnt};
                            cell_write <= #TCQ 1;
                            alloc_ID <= #TCQ 1;
                            to_hbm <= #TCQ 1;
                            alloc_bucket <= #TCQ 1;
                            cnt <= #TCQ 1;
                            PD <= #TCQ PD_in;
                            cell_port <= #TCQ PD_in[PORT_START+PORT_NUM_WIDTH-1:PORT_START];
                            if (PD_in[CELL_NUM_START+CELL_NUM_WIDTH-1:CELL_NUM_START] == 1) begin
                                PD_rd <= #TCQ 1;
                            end
                            else begin
                                PD_rd <= #TCQ 0;
                            end
                        end
                        else begin
                            // drop
                            state <= #TCQ PD_DROP;
                            cell_write <= #TCQ 0;
                            cnt <= #TCQ 1;
                            if (PD_in[CELL_NUM_START+CELL_NUM_WIDTH-1:CELL_NUM_START] == 1) begin
                                PD_rd <= #TCQ 1;
                            end
                            else begin
                                PD_rd <= #TCQ 0;
                            end
                        end
                    end 
                end
                PD_FIRST: begin
                    alloc_ID <= #TCQ 0;
                    cell_write <= #TCQ 1;
                    cell_write_head <= #TCQ cell_write_addr;
                    cell_port <= #TCQ port;
                    wbuffer_addr_head <= #TCQ wbuffer_addr[ch];
                    hbm_addr_head <= #TCQ hbm_bucket_addr;
                    if (cell_num == 1) begin
                        cell_write_tail <= #TCQ cell_write_addr;
                        
                        PD_valid_out <= #TCQ 1;
                        if (location == 0) begin
                            PD_out <= #TCQ {cell_write_addr, cell_write_addr, location, next_PD_ID, port, pkt_len, cell_num};
                        end
                        else begin
                            PD_out <= #TCQ {wbuffer_addr[ch], hbm_bucket_addr, location, next_PD_ID, port, pkt_len, cell_num};
                        end
                        PD_port <= #TCQ port;
                        if (PD_valid_in) begin
                            if ((free_sram_cells > PD_in[CELL_NUM_START+CELL_NUM_WIDTH-1:CELL_NUM_START]) 
                        && (pd_queue_full[port] == 0)) begin
                                // to sram
                                location <= #TCQ 0;
                                state <= #TCQ PD_FIRST;
                                cell_write <= #TCQ 1;
                                alloc_ID <= #TCQ 1;
                                cnt <= #TCQ 1;
                                PD <= #TCQ PD_in;
                                cell_port <= #TCQ PD_in[PORT_START+PORT_NUM_WIDTH-1:PORT_START];
                                if (PD_in[CELL_NUM_START+CELL_NUM_WIDTH-1:CELL_NUM_START] == 1) begin
                                    PD_rd <= #TCQ 1;
                                end
                                else begin
                                    PD_rd <= #TCQ 0;
                                end
                            end
                            else if ((free_wbuffer_cells[ch] > cell_num) && (pd_queue_full[port] == 0)) begin
                                // to dram
                                location <= #TCQ 1;
                                state <= #TCQ PD_FIRST;
                                cell_write <= #TCQ 1;
                                hbm_cell_addr <= #TCQ {hbm_bucket_addr, cnt};
                                alloc_ID <= #TCQ 1;
                                to_hbm <= #TCQ 1;
                                alloc_bucket <= #TCQ 1;
                                cnt <= #TCQ 1;
                                PD <= #TCQ PD_in;
                                cell_port <= #TCQ PD_in[PORT_START+PORT_NUM_WIDTH-1:PORT_START];
                                if (PD_in[CELL_NUM_START+CELL_NUM_WIDTH-1:CELL_NUM_START] == 1) begin
                                    PD_rd <= #TCQ 1;
                                end
                                else begin
                                    PD_rd <= #TCQ 0;
                                end
                            end
                            else begin
                                // drop
                                state <= #TCQ PD_DROP;
                                cell_write <= #TCQ 0;
                                cnt <= #TCQ 1;
                                if (PD_in[CELL_NUM_START+CELL_NUM_WIDTH-1:CELL_NUM_START] == 1) begin
                                    PD_rd <= #TCQ 1;
                                end
                                else begin
                                    PD_rd <= #TCQ 0;
                                end
                            end
                        end
                        else begin
                            state <= #TCQ IDLE;
                            location <= #TCQ 0;
                            cell_write <= #TCQ 0;
                            cnt <= #TCQ 0;
                        end
                    end
                    else if (cell_num == 2) begin
                        if (location == 1) begin
                            to_hbm <= #TCQ 1;
                            hbm_cell_addr <= #TCQ {hbm_bucket_addr, cnt};
                        end
                        cnt <= #TCQ cnt + 1;
                        PD_rd <= #TCQ 1;
                        state <= #TCQ PD_LAST;
                    end
                    else begin
                        if (location == 1) begin
                            to_hbm <= #TCQ 1;
                            hbm_cell_addr <= #TCQ {hbm_bucket_addr, cnt};
                        end
                        cnt <= #TCQ cnt + 1;
                        state <= #TCQ PD_MID;
                    end
                end
                PD_MID: begin
                    if (location == 1) begin
                        to_hbm <= #TCQ 1;
                        hbm_cell_addr <= #TCQ {hbm_bucket_addr, cnt};
                    end
                    cnt <= #TCQ cnt + 1;
                    if (cnt == cell_num - 1) begin
                        state <= #TCQ PD_LAST;
                        PD_rd <= #TCQ 1;
                    end
                end
                PD_LAST: begin
                    cell_write_tail <= #TCQ cell_write_addr;
                    PD_valid_out <= #TCQ 1;
                    if (location == 0) begin
                        PD_out <= #TCQ {cell_write_head, cell_write_addr, location, next_PD_ID, port, pkt_len, cell_num};
                    end
                    else begin
                        PD_out <= #TCQ {wbuffer_addr_head, hbm_addr_head, location, next_PD_ID, port, pkt_len, cell_num};
                    end
                    PD_port <= #TCQ port;
                    if (PD_valid_in) begin
                        if ((free_sram_cells > PD_in[CELL_NUM_START+CELL_NUM_WIDTH-1:CELL_NUM_START]) 
                        && (pd_queue_full[port] == 0)) begin
                            // to sram
                            location <= #TCQ 0;
                            state <= #TCQ PD_FIRST;
                            cell_write <= #TCQ 1;
                            alloc_ID <= #TCQ 1;
                            cnt <= #TCQ 1;
                            PD <= #TCQ PD_in;
                            cell_port <= #TCQ PD_in[PORT_START+PORT_NUM_WIDTH-1:PORT_START];
                            if (PD_in[CELL_NUM_START+CELL_NUM_WIDTH-1:CELL_NUM_START] == 1) begin
                                PD_rd <= #TCQ 1;
                            end
                            else begin
                                PD_rd <= #TCQ 0;
                            end
                        end
                        else if ((free_wbuffer_cells[ch] > cell_num) && (pd_queue_full[port] == 0)) begin
                            // to dram
                            location <= #TCQ 1;
                            state <= #TCQ PD_FIRST;
                            cell_write <= #TCQ 1;
                            alloc_ID <= #TCQ 1;
                            to_hbm <= #TCQ 1;
                            alloc_bucket <= #TCQ 1;
                            cnt <= #TCQ 1;
                            PD <= #TCQ PD_in;
                            cell_port <= #TCQ PD_in[PORT_START+PORT_NUM_WIDTH-1:PORT_START];
                            if (PD_in[CELL_NUM_START+CELL_NUM_WIDTH-1:CELL_NUM_START] == 1) begin
                                PD_rd <= #TCQ 1;
                            end
                            else begin
                                PD_rd <= #TCQ 0;
                            end
                        end
                        else begin
                            // drop
                            state <= #TCQ PD_DROP;
                            cell_write <= #TCQ 0;
                            cnt <= #TCQ 1;
                            if (PD_in[CELL_NUM_START+CELL_NUM_WIDTH-1:CELL_NUM_START] == 1) begin
                                PD_rd <= #TCQ 1;
                            end
                            else begin
                                PD_rd <= #TCQ 0;
                            end
                        end
                    end
                    else begin
                        state <= #TCQ IDLE;
                        location <= #TCQ 0;
                        cell_write <= #TCQ 0;
                        cnt <= #TCQ 0;
                    end
                end
                PD_DROP: begin
                    if (cell_num == 1) begin
                        PD_drop <= #TCQ 1;
                        if (PD_valid_in) begin
                            if ((free_sram_cells > PD_in[CELL_NUM_START+CELL_NUM_WIDTH-1:CELL_NUM_START]) 
                        && (pd_queue_full[port] == 0)) begin
                            // to sram
                                location <= #TCQ 0;
                                state <= #TCQ PD_FIRST;
                                cell_write <= #TCQ 1;
                                alloc_ID <= #TCQ 1;
                                cnt <= #TCQ 1;
                                PD <= #TCQ PD_in;
                                cell_port <= #TCQ PD_in[PORT_START+PORT_NUM_WIDTH-1:PORT_START];
                                if (PD_in[CELL_NUM_START+CELL_NUM_WIDTH-1:CELL_NUM_START] == 1) begin
                                    PD_rd <= #TCQ 1;
                                end
                                else begin
                                    PD_rd <= #TCQ 0;
                                end
                            end
                            else if ((free_wbuffer_cells[ch] > cell_num) && (pd_queue_full[port] == 0)) begin
                                // to dram
                                location <= #TCQ 1;
                                state <= #TCQ PD_FIRST;
                                cell_write <= #TCQ 1;
                                alloc_ID <= #TCQ 1;
                                to_hbm <= #TCQ 1;
                                alloc_bucket <= #TCQ 1;
                                cnt <= #TCQ 1;
                                PD <= #TCQ PD_in;
                                cell_port <= #TCQ PD_in[PORT_START+PORT_NUM_WIDTH-1:PORT_START];
                                if (PD_in[CELL_NUM_START+CELL_NUM_WIDTH-1:CELL_NUM_START] == 1) begin
                                    PD_rd <= #TCQ 1;
                                end
                                else begin
                                    PD_rd <= #TCQ 0;
                                end
                            end
                            else begin
                                // drop
                                state <= #TCQ PD_DROP;
                                cell_write <= #TCQ 0;
                                cnt <= #TCQ 1;
                                if (PD_in[CELL_NUM_START+CELL_NUM_WIDTH-1:CELL_NUM_START] == 1) begin
                                    PD_rd <= #TCQ 1;
                                end
                                else begin
                                    PD_rd <= #TCQ 0;
                                end
                            end
                        end
                        else begin
                            state <= #TCQ IDLE;
                            cell_write <= #TCQ 0;
                            cnt <= #TCQ 0;
                        end
                    end
                    else begin
                        cnt <= #TCQ cnt + 1;
                        if (cnt == cell_num - 1) begin
                            state <= #TCQ PD_DROP_LAST;
                            PD_rd <= #TCQ 1;
                        end
                    end
                end
                PD_DROP_LAST: begin
                    PD_drop <= #TCQ 1;
                    if (PD_valid_in) begin
                        if ((free_sram_cells > PD_in[CELL_NUM_START+CELL_NUM_WIDTH-1:CELL_NUM_START]) 
                        && (pd_queue_full[port] == 0)) begin
                            // to sram
                            location <= #TCQ 0;
                            state <= #TCQ PD_FIRST;
                            cell_write <= #TCQ 1;
                            alloc_ID <= #TCQ 1;
                            cnt <= #TCQ 1;
                            PD <= #TCQ PD_in;
                            cell_port <= #TCQ PD_in[PORT_START+PORT_NUM_WIDTH-1:PORT_START];
                            if (PD_in[CELL_NUM_START+CELL_NUM_WIDTH-1:CELL_NUM_START] == 1) begin
                                PD_rd <= #TCQ 1;
                            end
                            else begin
                                PD_rd <= #TCQ 0;
                            end
                        end
                        else if ((free_wbuffer_cells[ch] > cell_num) && (pd_queue_full[port] == 0)) begin
                            // to dram
                            location <= #TCQ 1;
                            state <= #TCQ PD_FIRST;
                            cell_write <= #TCQ 1;
                            alloc_ID <= #TCQ 1;
                            to_hbm <= #TCQ 1;
                            alloc_bucket <= #TCQ 1;
                            cnt <= #TCQ 1;
                            PD <= #TCQ PD_in;
                            cell_port <= #TCQ PD_in[PORT_START+PORT_NUM_WIDTH-1:PORT_START];
                            if (PD_in[CELL_NUM_START+CELL_NUM_WIDTH-1:CELL_NUM_START] == 1) begin
                                PD_rd <= #TCQ 1;
                            end
                            else begin
                                PD_rd <= #TCQ 0;
                            end
                        end
                        else begin
                            // drop
                            state <= #TCQ PD_DROP;
                            cell_write <= #TCQ 0;
                            cnt <= #TCQ 1;
                            if (PD_in[CELL_NUM_START+CELL_NUM_WIDTH-1:CELL_NUM_START] == 1) begin
                                PD_rd <= #TCQ 1;
                            end
                            else begin
                                PD_rd <= #TCQ 0;
                            end
                        end
                    end
                    else begin
                        state <= #TCQ IDLE;
                        cell_write <= #TCQ 0;
                        cnt <= #TCQ 0;
                    end
                end
            endcase
        end
    end
endmodule
