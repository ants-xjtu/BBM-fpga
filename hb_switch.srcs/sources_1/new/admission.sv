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
    parameter CELL_SRAM_ADDR_WIDTH = 12,
    parameter HBM_BUCKET_ADDR_WIDTH = 20,
    parameter CELL_HBM_ADDR_WIDTH = 23,
    parameter CELL_WBUFFER_ADDR_WIDTH = 6,
    parameter CELL_GLOBAL_NUM_WIDTH = 20,
    parameter CELL_NUM_WIDTH = 6,
    parameter PKT_LEN_WIDTH = 14,
    parameter PORT_WIDTH = 4,
    parameter PORT_NUM = 4,
    parameter AXI_PORT_NUM = 4,
    parameter AXI_PORT_WIDTH = 4,
    parameter PD_ID_WIDTH = 18,
    localparam INTERLEAVE = 0,
    localparam PARALLEL = 1,
    parameter ADDR_MAP = INTERLEAVE,
    parameter TCQ = 1
)(
    input clk,
    input rst_n,
    // PD ID
    input [PD_ID_WIDTH-1:0] next_pd_id,
    output reg alloc_id,
    // PD in
    input [PD_WIDTH-1:0] pd_in,
    input pd_valid_in,
    output reg pd_rd,
    // PD out
    output reg [PD_WIDTH-1:0] pd_out,
    output reg pd_valid_out,
    output reg pd_drop,
    output reg [PORT_WIDTH-1:0] pd_port,
    // cell in
    input [CELL_DATA_WIDTH-1:0] cell_in,
    input cell_valid_in,
    output reg cell_rd,
    // cell out
    output [CELL_DATA_WIDTH-1:0] cell_write,
    output reg cell_write_en,
    output cell_write_location,
    output reg [PORT_WIDTH-1:0] cell_write_port,
    output [PD_ID_WIDTH-1:0] cell_write_pd_id,
    input [CELL_SRAM_ADDR_WIDTH-1:0] cell_write_sram_addr,
    input [HBM_BUCKET_ADDR_WIDTH-1:0] next_hbm_bucket_addr,
    output reg [CELL_HBM_ADDR_WIDTH-1:0] cell_write_hbm_addr,
    output reg alloc_bucket,
    output reg [AXI_PORT_WIDTH-1:0] cell_write_dram_axi_port,
    input [CELL_WBUFFER_ADDR_WIDTH-1:0] next_wbuffer_addr [0:AXI_PORT_NUM-1],
    // counters
    input [CELL_SRAM_ADDR_WIDTH:0] free_sram_cells,
    input [CELL_GLOBAL_NUM_WIDTH:0] pd_global_queue_len [0:PORT_NUM-1],
    input pd_global_queue_full [0:PORT_NUM-1],
    input [CELL_WBUFFER_ADDR_WIDTH:0] free_wbuffer_cells [0:AXI_PORT_NUM-1],
    // debug
    output [2:0] d_state,
    output d_pd_valid_in,
    output [CELL_NUM_WIDTH-1:0] d_cnt,
    output [CELL_NUM_WIDTH-1:0] d_cell_num
    );

    parameter CELL_NUM_START = 0;
    parameter PKT_LEN_START = CELL_NUM_START + CELL_NUM_WIDTH;
    parameter PORT_START = PKT_LEN_START + PKT_LEN_WIDTH;
    parameter PD_ID_START = PORT_START + PORT_WIDTH;
    parameter LOCATION_START = PD_ID_START + PD_ID_WIDTH;

    parameter SRAM_TAIL_START = LOCATION_START + 1;
    parameter SRAM_HEAD_START = SRAM_TAIL_START + CELL_SRAM_ADDR_WIDTH;

    parameter HBM_ADDR_START = LOCATION_START + 1;
    parameter WBUFFER_ADDR_START = HBM_ADDR_START + HBM_BUCKET_ADDR_WIDTH;

    parameter IDLE = 3'b000;
    parameter PD_FIRST = 3'b001;
    parameter PD_MID = 3'b010;
    parameter PD_LAST = 3'b011;
    parameter PD_DROP = 3'b100;
    parameter PD_DROP_LAST = 3'b101;

    reg [PD_WIDTH-1:0] pd;
    reg [2:0] state;

    wire [CELL_NUM_WIDTH-1:0] cell_num = pd[CELL_NUM_WIDTH-1:CELL_NUM_START];
    wire [PKT_LEN_WIDTH-1:0] pkt_len = pd[PKT_LEN_START+PKT_LEN_WIDTH-1:PKT_LEN_START];
    wire [PORT_WIDTH-1:0] port = pd[PORT_START+PORT_WIDTH-1:PORT_START];

    reg [CELL_SRAM_ADDR_WIDTH-1:0] cell_write_tail;
    reg [CELL_SRAM_ADDR_WIDTH-1:0] cell_write_head;
    reg location;
    reg [CELL_NUM_WIDTH-1:0] cnt;
    reg [1:0] cell_num_in_bucket;

    reg [HBM_BUCKET_ADDR_WIDTH-1:0] hbm_bucket_addr;
    reg [CELL_WBUFFER_ADDR_WIDTH-1:0] wbuffer_addr; 

    assign cell_write = cell_in;
    assign cell_write_location = location;
    assign cell_write_pd_id = next_pd_id;

    // debug
    assign d_state = state;
    assign d_pd_valid_in = pd_valid_in;
    assign d_cnt = cnt;
    assign d_cell_num = cell_num;

    always @(*) begin
        if (ADDR_MAP == INTERLEAVE) begin
            cell_write_dram_axi_port = next_hbm_bucket_addr[1:0];
        end
        else begin
            cell_write_dram_axi_port = 0;
        end
    end

    integer i;
    always @(posedge clk) begin
        if (~rst_n) begin
            state <= #TCQ IDLE;
            pd_rd <= #TCQ 0;
            pd_drop <= #TCQ 0;
            cell_write_en <= #TCQ 0;
            cell_write_port <= #TCQ 0;
            cnt <= #TCQ 0;
            cell_rd <= #TCQ 0;
            pd_valid_out <= #TCQ 0; 
            alloc_id <= #TCQ 0;
            alloc_bucket <= #TCQ 0;
            cell_num_in_bucket <= #TCQ 0;
        end
        else begin
            cell_rd <= #TCQ 1;
            pd_valid_out <= #TCQ 0;
            pd_drop <= #TCQ 0;
            alloc_id <= #TCQ 0;
            alloc_bucket <= #TCQ 0;
            case (state)
                IDLE: begin
                    if (pd_valid_in) begin
                        if ((free_sram_cells > pd_in[CELL_NUM_START+CELL_NUM_WIDTH-1:CELL_NUM_START]) 
                            && (pd_global_queue_full[pd_in[PORT_START+PORT_WIDTH-1:PORT_START]] == 0)) begin
                            // to sram
                            location <= #TCQ 0;
                            state <= #TCQ PD_FIRST;
                            cell_write_en <= #TCQ 1;
                            cnt <= #TCQ 1;
                            pd <= #TCQ pd_in;
                            cell_write_port <= #TCQ pd_in[PORT_START+PORT_WIDTH-1:PORT_START];
                        end
                        else if ((free_wbuffer_cells[cell_write_dram_axi_port] > pd_in[CELL_NUM_START+CELL_NUM_WIDTH-1:CELL_NUM_START]) 
                            && (pd_global_queue_full[pd_in[PORT_START+PORT_WIDTH-1:PORT_START]] == 0)) begin
                            // to dram
                            location <= #TCQ 1;
                            state <= #TCQ PD_FIRST;
                            if (ADDR_MAP == INTERLEAVE) begin
                                cell_write_hbm_addr <= #TCQ {next_hbm_bucket_addr[HBM_BUCKET_ADDR_WIDTH-1:2], cell_num_in_bucket, 3'b000};
                            end
                            else begin
                                cell_write_hbm_addr <= #TCQ {next_hbm_bucket_addr, cell_num_in_bucket, 1'b0};
                            end
                            cell_write_en <= #TCQ 1;
                            cnt <= #TCQ 1;
                            cell_num_in_bucket <= #TCQ 1;
                            pd <= #TCQ pd_in;
                            cell_write_port <= #TCQ pd_in[PORT_START+PORT_WIDTH-1:PORT_START];
                        end
                        else begin
                            // drop
                            pd <= #TCQ pd_in;
                            state <= #TCQ PD_DROP;
                            cell_write_en <= #TCQ 0;
                            cnt <= #TCQ 1;
                        end
                    end
                end
                PD_FIRST: begin
                    cell_write_en <= #TCQ 1;
                    cell_write_head <= #TCQ cell_write_sram_addr;
                    cell_write_port <= #TCQ port;
                    wbuffer_addr <= #TCQ next_wbuffer_addr[cell_write_dram_axi_port];
                    hbm_bucket_addr <= #TCQ next_hbm_bucket_addr;
                    cnt <= #TCQ cnt + 1;
                    state <= #TCQ PD_MID;
                    if (location == 1) begin
                        cell_num_in_bucket <= #TCQ cell_num_in_bucket + 1;
                        if (ADDR_MAP == INTERLEAVE) begin
                            cell_write_hbm_addr <= #TCQ {next_hbm_bucket_addr[HBM_BUCKET_ADDR_WIDTH-1:2], cell_num_in_bucket, 3'b000};
                        end
                        else begin
                            cell_write_hbm_addr <= #TCQ {next_hbm_bucket_addr, cell_num_in_bucket, 1'b0};
                        end
                    end
                end
                PD_MID: begin
                    cell_write_port <= #TCQ port;
                    cnt <= #TCQ cnt + 1;
                    if (location == 1) begin
                        cell_num_in_bucket <= #TCQ cell_num_in_bucket + 1;
                        if (ADDR_MAP == INTERLEAVE) begin
                            cell_write_hbm_addr <= #TCQ {next_hbm_bucket_addr[HBM_BUCKET_ADDR_WIDTH-1:2], cell_num_in_bucket, 3'b000};
                        end
                        else begin
                            cell_write_hbm_addr <= #TCQ {next_hbm_bucket_addr, cell_num_in_bucket, 1'b0};
                        end
                    end
                    if (cnt == cell_num - 1) begin
                        state <= #TCQ PD_LAST;
                        pd_rd <= #TCQ 1;
                        alloc_id <= #TCQ 1;
                        if (location == 1) begin
                            alloc_bucket <= #TCQ 1;
                        end
                    end
                end
                PD_LAST: begin
                    // cell_write_tail <= #TCQ cell_write_addr;
                    pd_valid_out <= #TCQ 1;
                    pd_rd <= #TCQ 0;
                    alloc_id <= #TCQ 0;
                    alloc_bucket <= #TCQ 0;
                    if (location == 0) begin
                        pd_out <= #TCQ {cell_write_head, cell_write_sram_addr, location, next_pd_id, port, pkt_len, cell_num};
                    end
                    else begin
                        pd_out <= #TCQ {wbuffer_addr, hbm_bucket_addr, location, next_pd_id, port, pkt_len, cell_num};
                    end
                    pd_port <= #TCQ port;
                    if (pd_valid_in) begin
                        if ((free_sram_cells > pd_in[CELL_NUM_START+CELL_NUM_WIDTH-1:CELL_NUM_START]) 
                            && (pd_global_queue_full[pd_in[PORT_START+PORT_WIDTH-1:PORT_START]] == 0)) begin
                            // to sram
                            location <= #TCQ 0;
                            state <= #TCQ PD_FIRST;
                            cell_write_en <= #TCQ 1;
                            cnt <= #TCQ 1;
                            pd <= #TCQ pd_in;
                            cell_write_port <= #TCQ pd_in[PORT_START+PORT_WIDTH-1:PORT_START];
                        end
                        else if ((free_wbuffer_cells[cell_write_dram_axi_port] > pd_in[CELL_NUM_START+CELL_NUM_WIDTH-1:CELL_NUM_START]) 
                            && (pd_global_queue_full[pd_in[PORT_START+PORT_WIDTH-1:PORT_START]] == 0)) begin
                            // to dram
                            location <= #TCQ 1;
                            state <= #TCQ PD_FIRST;
                            if (ADDR_MAP == INTERLEAVE) begin
                                cell_write_hbm_addr <= #TCQ {next_hbm_bucket_addr[HBM_BUCKET_ADDR_WIDTH-1:2], cell_num_in_bucket, 3'b000};
                            end
                            else begin
                                cell_write_hbm_addr <= #TCQ {next_hbm_bucket_addr, cell_num_in_bucket, 1'b0};
                            end
                            cell_write_en <= #TCQ 1;
                            cnt <= #TCQ 1;
                            cell_num_in_bucket <= #TCQ 1;
                            pd <= #TCQ pd_in;
                            cell_write_port <= #TCQ pd_in[PORT_START+PORT_WIDTH-1:PORT_START];
                        end
                        else begin
                            // drop
                            pd <= #TCQ pd_in;
                            state <= #TCQ PD_DROP;
                            cell_write_en <= #TCQ 0;
                            cnt <= #TCQ 1;
                        end
                    end
                    else begin
                        cnt <= #TCQ 0;
                        state <= #TCQ IDLE;
                        cell_write_en <= #TCQ 0;
                    end
                end
                PD_DROP: begin
                    cnt <= #TCQ cnt + 1;
                    if (cnt == cell_num - 1) begin
                        state <= #TCQ PD_DROP_LAST;
                        pd_rd <= #TCQ 1;
                    end
                end
                PD_DROP_LAST: begin
                    pd_rd <= #TCQ 0;
                    pd_drop <= #TCQ 1;
                    if (pd_valid_in) begin
                        if ((free_sram_cells > pd_in[CELL_NUM_START+CELL_NUM_WIDTH-1:CELL_NUM_START]) 
                            && (pd_global_queue_full[pd_in[PORT_START+PORT_WIDTH-1:PORT_START]] == 0)) begin
                            // to sram
                            location <= #TCQ 0;
                            state <= #TCQ PD_FIRST;
                            cell_write_en <= #TCQ 1;
                            cnt <= #TCQ 1;
                            pd <= #TCQ pd_in;
                            cell_write_port <= #TCQ pd_in[PORT_START+PORT_WIDTH-1:PORT_START];
                        end
                        else if ((free_wbuffer_cells[cell_write_dram_axi_port] > pd_in[CELL_NUM_START+CELL_NUM_WIDTH-1:CELL_NUM_START]) 
                            && (pd_global_queue_full[pd_in[PORT_START+PORT_WIDTH-1:PORT_START]] == 0)) begin
                            // to dram
                            location <= #TCQ 1;
                            state <= #TCQ PD_FIRST;
                            if (ADDR_MAP == INTERLEAVE) begin
                                cell_write_hbm_addr <= #TCQ {next_hbm_bucket_addr[HBM_BUCKET_ADDR_WIDTH-1:2], cell_num_in_bucket, 3'b000};
                            end
                            else begin
                                cell_write_hbm_addr <= #TCQ {next_hbm_bucket_addr, cell_num_in_bucket, 1'b0};
                            end
                            cell_write_en <= #TCQ 1;
                            cnt <= #TCQ 1;
                            cell_num_in_bucket <= #TCQ 1;
                            pd <= #TCQ pd_in;
                            cell_write_port <= #TCQ pd_in[PORT_START+PORT_WIDTH-1:PORT_START];
                        end
                        else begin
                            // drop
                            pd <= #TCQ pd_in;
                            state <= #TCQ PD_DROP;
                            cell_write_en <= #TCQ 0;
                            cnt <= #TCQ 1;
                        end
                    end
                    else begin
                        cnt <= #TCQ 0;
                        state <= #TCQ IDLE;
                        cell_write_en <= #TCQ 0;
                    end
                end
            endcase
        end
    end
endmodule
