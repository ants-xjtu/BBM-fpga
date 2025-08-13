`timescale 1ns / 1ps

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
    parameter PD_JUDGE = 3'b001;
    parameter PD_ENQ_SRAM = 3'b010;
    parameter PD_ENQ_SRAM_LAST = 3'b011;
    parameter PD_ENQ_DRAM = 3'b100;
    parameter PD_ENQ_DRAM_LAST = 3'b101;
    parameter PD_DROP = 3'b110;
    parameter PD_DROP_LAST = 3'b111;

    reg [PD_WIDTH-1:0] pd = 0;
    reg [2:0] state = 0;

    wire [CELL_NUM_WIDTH-1:0] cell_num = pd[CELL_NUM_WIDTH-1:CELL_NUM_START];
    wire [PKT_LEN_WIDTH-1:0] pkt_len = pd[PKT_LEN_START+PKT_LEN_WIDTH-1:PKT_LEN_START];
    wire [PORT_WIDTH-1:0] port = pd[PORT_START+PORT_WIDTH-1:PORT_START];

    reg [CELL_SRAM_ADDR_WIDTH-1:0] cell_write_tail = 0;
    reg [CELL_SRAM_ADDR_WIDTH-1:0] cell_write_head = 0;
    reg location = 0;
    reg [CELL_NUM_WIDTH-1:0] cnt = 0;
    reg [1:0] cell_num_in_bucket = 0;

    reg [HBM_BUCKET_ADDR_WIDTH-1:0] hbm_bucket_addr = 0;
    reg [CELL_WBUFFER_ADDR_WIDTH-1:0] wbuffer_addr = 0; 

    reg [1:0] pd_judge_result = 0;

    localparam ENQ_SRAM = 2'b00;
    localparam ENQ_DRAM = 2'b01;
    localparam DROP = 2'b10;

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

    always @(*) begin
        case (state)
            IDLE : begin
                pd_judge_result = 0;
                location = 0;
                alloc_id = 0;
                alloc_bucket = 0;
                pd_drop = 0;
                cell_write_en = 0;
                cell_write_port = 0;
                pd_valid_out = 0;
                cell_write_hbm_addr = 0;
                pd_out = 0;
                pd_port = 0;
            end
            PD_JUDGE : begin
                if ((free_sram_cells >= cell_num) && (pd_global_queue_full[port] == 0)) begin
                    pd_judge_result = ENQ_SRAM;
                    location = 0;
                    alloc_id = 0;
                    alloc_bucket = 0;
                    pd_drop = 0;
                    cell_write_en = 1;
                    cell_write_port = port;
                    pd_valid_out = 0;
                    cell_write_hbm_addr = 0;
                    pd_out = 0;
                    pd_port = 0;
                end
                else if ((free_wbuffer_cells[cell_write_dram_axi_port] >= cell_num) 
                    && (pd_global_queue_full[port] == 0)) begin
                    pd_judge_result = ENQ_DRAM;
                    location = 1;
                    alloc_id = 0;
                    alloc_bucket = 0;
                    pd_drop = 0;
                    cell_write_en = 1;
                    cell_write_port = port;
                    pd_valid_out = 0;
                    if (ADDR_MAP == INTERLEAVE) begin
                        cell_write_hbm_addr = {next_hbm_bucket_addr[HBM_BUCKET_ADDR_WIDTH-1:2], cell_num_in_bucket, 3'b000};
                    end
                    else begin
                        cell_write_hbm_addr = {next_hbm_bucket_addr, cell_num_in_bucket, 1'b0};
                    end
                    pd_out = 0;
                    pd_port = 0;
                end
                else begin
                    pd_judge_result = DROP;
                    location = 0;
                    alloc_id = 0;
                    alloc_bucket = 0;
                    pd_drop = 0;
                    cell_write_en = 0;
                    cell_write_port = port;
                    pd_valid_out = 0;
                    cell_write_hbm_addr = 0;
                    pd_out = 0;
                    pd_port = 0;
                end
            end
            PD_ENQ_SRAM : begin
                pd_judge_result = 0;
                location = 0;
                alloc_id = 0;
                alloc_bucket = 0;
                pd_drop = 0;
                cell_write_en = 1;
                cell_write_port = port;
                pd_valid_out = 0;
                cell_write_hbm_addr = 0;
                pd_out = 0;
                pd_port = 0;
            end
            PD_ENQ_SRAM_LAST : begin
                pd_judge_result = 0;
                location = 0;
                alloc_id = 1;
                alloc_bucket = 0;
                pd_drop = 0;
                cell_write_en = 1;
                cell_write_port = port;
                pd_valid_out = 1;
                cell_write_hbm_addr = 0;
                pd_out = {cell_write_head, cell_write_sram_addr, location, next_pd_id, port, pkt_len, cell_num};
                pd_port = port;
            end
            PD_ENQ_DRAM : begin
                pd_judge_result = 0;
                location = 1;
                alloc_id = 0;
                alloc_bucket = 0;
                pd_drop = 0;
                cell_write_en = 1;
                cell_write_port = port;
                pd_valid_out = 0;
                if (ADDR_MAP == INTERLEAVE) begin
                    cell_write_hbm_addr = {next_hbm_bucket_addr[HBM_BUCKET_ADDR_WIDTH-1:2], cell_num_in_bucket, 3'b000};
                end
                else begin
                    cell_write_hbm_addr = {next_hbm_bucket_addr, cell_num_in_bucket, 1'b0};
                end
                pd_out = 0;
                pd_port = 0;
            end
            PD_ENQ_DRAM_LAST : begin
                pd_judge_result = 0;
                location = 1;
                alloc_id = 1;
                alloc_bucket = 1;
                pd_drop = 0;
                cell_write_en = 1;
                cell_write_port = port;
                pd_valid_out = 1;
                if (ADDR_MAP == INTERLEAVE) begin
                    cell_write_hbm_addr = {next_hbm_bucket_addr[HBM_BUCKET_ADDR_WIDTH-1:2], cell_num_in_bucket, 3'b000};
                end
                else begin
                    cell_write_hbm_addr = {next_hbm_bucket_addr, cell_num_in_bucket, 1'b0};
                end
                pd_out = {wbuffer_addr, hbm_bucket_addr, location, next_pd_id, port, pkt_len, cell_num};
                pd_port = port;
            end
            PD_DROP : begin
                pd_judge_result = 0;
                location = 0;
                alloc_id = 0;
                alloc_bucket = 0;
                pd_drop = 0;
                cell_write_en = 0;
                cell_write_port = port;
                pd_valid_out = 0;
                cell_write_hbm_addr = 0;
                pd_out = 0;
                pd_port = 0;
            end
            PD_DROP_LAST : begin
                pd_judge_result = 0;
                location = 0;
                alloc_id = 0;
                alloc_bucket = 0;
                pd_drop = 1;
                cell_write_en = 0;
                cell_write_port = port;
                cell_write_hbm_addr = 0;
                pd_valid_out = 0;
                pd_out = 0;
                pd_port = 0;
            end
            default: begin
                pd_judge_result = 0;
                location = 0;
                alloc_id = 0;
                alloc_bucket = 0;
                pd_drop = 0;
                cell_write_en = 0;
                cell_write_port = 0;
                cell_write_hbm_addr = 0;
                pd_valid_out = 0;
                pd_out = 0;
                pd_port = 0;
            end
        endcase
    end

    integer i;
    always @(posedge clk) begin
        if (~rst_n) begin
            state <= #TCQ IDLE;
            cell_rd <= #TCQ 0;
            pd_rd <= #TCQ 0;
        end
        else begin
            cell_rd <= #TCQ 1;
            case (state)
                IDLE: begin
                    if (pd_valid_in) begin
                        pd <= #TCQ pd_in;
                        state <= #TCQ PD_JUDGE;
                        cnt <= # TCQ 1;
                        pd_rd <= #TCQ 0;
                    end
                    else begin
                        pd_rd <= #TCQ 1;
                    end
                end
                PD_JUDGE: begin
                    cell_write_en <= #TCQ 1;
                    cell_write_head <= #TCQ cell_write_sram_addr;
                    wbuffer_addr <= #TCQ next_wbuffer_addr[cell_write_dram_axi_port];
                    hbm_bucket_addr <= #TCQ next_hbm_bucket_addr;
                    cnt <= #TCQ cnt + 1;
                    if (pd_judge_result == ENQ_SRAM) begin
                        state <= #TCQ PD_ENQ_SRAM;
                    end
                    else if (pd_judge_result == ENQ_DRAM) begin
                        state <= #TCQ PD_ENQ_DRAM;
                        cell_num_in_bucket <= #TCQ cell_num_in_bucket + 1;
                    end
                    else begin
                        state <= #TCQ PD_DROP;
                    end
                end
                PD_ENQ_SRAM: begin
                    cnt <= #TCQ cnt + 1;
                    if (cnt == cell_num - 1) begin
                        state <= #TCQ PD_ENQ_SRAM_LAST;
                        pd_rd <= #TCQ 1;
                    end
                    else begin
                        pd_rd <= #TCQ 0;
                    end
                end
                PD_ENQ_DRAM: begin
                    cnt <= #TCQ cnt + 1;
                    cell_num_in_bucket <= #TCQ cell_num_in_bucket + 1;
                    if (cnt == cell_num - 1) begin
                        state <= #TCQ PD_ENQ_DRAM_LAST;
                        pd_rd <= #TCQ 1;
                    end
                    else begin
                        pd_rd <= #TCQ 0;
                    end
                end
                PD_ENQ_SRAM_LAST: begin
                    cell_num_in_bucket <= # TCQ 0;
                    if (pd_valid_in) begin
                        pd <= #TCQ pd_in;
                        cnt <= # TCQ 1;
                        state <= #TCQ PD_JUDGE;
                        pd_rd <= #TCQ 0;
                    end
                    else begin
                        cnt <= #TCQ 0;
                        state <= #TCQ IDLE;
                        pd_rd <= #TCQ 1;
                    end
                end
                PD_ENQ_DRAM_LAST: begin
                    cell_num_in_bucket <= # TCQ 0;
                    if (pd_valid_in) begin
                        pd <= #TCQ pd_in;
                        cnt <= # TCQ 1;
                        state <= #TCQ PD_JUDGE;
                        pd_rd <= #TCQ 0;
                    end
                    else begin
                        cnt <= #TCQ 0;
                        state <= #TCQ IDLE; 
                        pd_rd <= #TCQ 1;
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
                    if (pd_valid_in) begin
                        pd <= #TCQ pd_in;
                        cnt <= # TCQ 1;
                        state <= #TCQ PD_JUDGE;
                        pd_rd <= #TCQ 0;
                    end
                    else begin
                        cnt <= #TCQ 0;
                        cell_num_in_bucket <= # TCQ 0;
                        state <= #TCQ IDLE;
                        pd_rd <= #TCQ 1; 
                    end
                end
                default: begin
                    state <= #TCQ IDLE;
                    cnt <= #TCQ 0;
                    cell_rd <= #TCQ 0;
                    cell_num_in_bucket <= #TCQ 0;
                    pd_rd <= #TCQ 0;
                end
            endcase
        end
    end
endmodule
