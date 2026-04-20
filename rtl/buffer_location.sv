`timescale 1ns / 1ps

module buffer_location #(
    parameter CELL_DATA_WIDTH = 4096,
    parameter SRAM_ADDR_WIDTH = 12,
    parameter CELL_NUM_WIDTH = 5,
    parameter PORT_WIDTH = 3,
    parameter PORT_NUM = 8,
    parameter TCQ = 1,
    parameter RANK_WIDTH = 16,
    parameter WBUFFER_ADDR_WIDTH = 6,
    parameter PD_CELL_NUM = 3,
    parameter VOQ_DEPTH_WIDTH = 15
)(
    input clk,
    input rst_n,
    // pkt in
    input [PORT_WIDTH-1:0] port_in,
    input [CELL_NUM_WIDTH-1:0] cell_num_in,
    input pkt_valid,
    output reg next_pkt,
    output reg pkt_drop,
    // cell in
    input [CELL_DATA_WIDTH-1:0] cell_in,
    input cell_valid_in,
    output reg cell_rd,
    // sram write
    output reg sram_write_en,
    output reg sram_enqueue,
    output reg [PORT_WIDTH-1:0] sram_enqueue_port,
    output reg [CELL_NUM_WIDTH-1:0] sram_enqueue_cell_num,
    output reg [SRAM_ADDR_WIDTH-1:0] sram_enqueue_start_buffer,
    input [SRAM_ADDR_WIDTH-1:0] sram_write_addr,
    // dram write
    output reg dram_write_en,
    output reg [CELL_DATA_WIDTH-1:0] cell_write,
    output reg [PORT_WIDTH-1:0] cell_port,
    // congestion manager
    input admission_grant_map [0:PORT_NUM-1],
    input voq_state [0:PORT_NUM-1],
    input [VOQ_DEPTH_WIDTH-1:0] voq_len [0:PORT_NUM-1],
    input [RANK_WIDTH-1:0] step [0:PORT_NUM-1],
    input [RANK_WIDTH-1:0] min_rank,
    input [RANK_WIDTH-1:0] median_rank,
    output reg [RANK_WIDTH-1:0] current_rank,
    // wbuffer
    input [WBUFFER_ADDR_WIDTH:0] wbuffer_usage,
    // start signal
    output reg running
    );

    localparam IDLE = 3'b000;
    localparam PD_JUDGE = 3'b001;
    localparam PD_ENQ = 3'b010;
    localparam PD_ENQ_LAST = 3'b011;
    localparam PD_DROP = 3'b100;
    localparam PD_DROP_LAST = 3'b101;

    // internal reg
    // need reset
    reg [2:0] state;
    reg [CELL_NUM_WIDTH-1:0] cnt;
    // do not need reset
    reg [PORT_WIDTH-1:0] port_in_reg = 0;
    reg [CELL_NUM_WIDTH-1:0] cell_num_in_reg = 0;
    reg [SRAM_ADDR_WIDTH-1:0] start_sram_buffer_reg = 0;
    reg [1:0] pd_judge_result;

    localparam DROP = 1'b0;
    localparam ADMIT = 1'b1;

    assign sram_enqueue_cell_num = cell_num_in_reg;
    assign sram_enqueue_port = port_in_reg;
    assign sram_enqueue_start_buffer = start_sram_buffer_reg;

    assign cell_write = cell_in;
    assign cell_port = port_in_reg;

    wire prev_decision;
    assign prev_decision = ~(voq_state[port_in_reg] && (wbuffer_usage < (1 << (WBUFFER_ADDR_WIDTH - 1)) || current_rank < median_rank) && wbuffer_usage < (1 << WBUFFER_ADDR_WIDTH) - PD_CELL_NUM - 1 && (|step[port_in_reg]));
    // decision = 0 -> dram_write_en
    reg decision;

    always @(*) begin
        case (state)
            IDLE: begin
                sram_write_en = 0;
                dram_write_en = 0;
                pkt_drop = 0;
                pd_judge_result = 0;
                sram_enqueue = 0;
            end
            PD_JUDGE: begin
                sram_enqueue = 0;
                // DT
                if (admission_grant_map[port_in_reg] == DROP) begin
                    pd_judge_result = DROP;
                    sram_write_en = 0;
                    dram_write_en = 0;
                    pkt_drop = 0;
                end
                else begin
                    pd_judge_result = ADMIT;
                    sram_write_en = prev_decision;
                    dram_write_en = ~prev_decision;
                    pkt_drop = 0;
                end
            end
            PD_ENQ: begin
                sram_enqueue = 0;
                pd_judge_result = 0;
                sram_write_en = decision;
                dram_write_en = ~decision;
                pkt_drop = 0;
            end
            PD_ENQ_LAST: begin
                sram_enqueue = decision;
                pd_judge_result = 0;
                sram_write_en = decision;
                dram_write_en = ~decision;
                pkt_drop = 0;
            end
            PD_DROP: begin
                sram_enqueue = 0;
                pd_judge_result = 0;
                sram_write_en = 0;
                dram_write_en = 0;
                pkt_drop = 0;
            end
            PD_DROP_LAST: begin
                sram_enqueue = 0;
                pd_judge_result = 0;
                sram_write_en = 0;
                dram_write_en = 0;
                pkt_drop = 1;
            end
            default: begin
                sram_enqueue = 0;
                pd_judge_result = 0;
                sram_write_en = 0;
                dram_write_en = 0;
                pkt_drop = 0;
            end
        endcase
    end

    reg [RANK_WIDTH-1:0] rank [0:PORT_NUM-1];

    integer i;
    always @(posedge clk) begin
        if (~rst_n) begin
            state <= #TCQ IDLE;
            cnt <= #TCQ 0;
            cell_rd <= #TCQ 0;
            next_pkt <= #TCQ 0;
            running <= #TCQ 0;
            decision <= #TCQ 0;
            current_rank <= #TCQ 0;
            for (i = 0; i < PORT_NUM; i++) begin
                rank[i] <= #TCQ 0;
            end
        end
        else begin
            running <= #TCQ 1;
            cell_rd <= #TCQ 1;

            for (i = 0; i < PORT_NUM; i++) begin
                if (voq_len[i] == 0) begin
                    rank[i] <= #TCQ 0;
                end
            end

            case (state)
                IDLE: begin
                    if (pkt_valid) begin
                        cell_num_in_reg <= #TCQ cell_num_in;
                        port_in_reg <= #TCQ port_in;
                        state <= #TCQ PD_JUDGE;
                        cnt <= # TCQ 1;
                        next_pkt <= #TCQ 0;
                        current_rank <= (rank[port_in] > min_rank ? rank[port_in] : min_rank);
                    end
                    else begin
                        next_pkt <= #TCQ 1;
                    end
                end
                PD_JUDGE: begin
                    start_sram_buffer_reg <= #TCQ sram_write_addr;
                    cnt <= #TCQ cnt + 1;
                    if (pd_judge_result == ADMIT) begin
                        state <= #TCQ PD_ENQ;
                    end
                    else begin
                        state <= #TCQ PD_DROP;
                    end

                    decision <= prev_decision;

                    if (~prev_decision) begin
                        rank[port_in_reg] <= (rank[port_in_reg] > min_rank ? rank[port_in_reg] : min_rank) + step[port_in_reg];
                    end
                end
                PD_ENQ: begin
                    cnt <= #TCQ cnt + 1;
                    if (cnt == cell_num_in_reg - 1) begin
                        state <= #TCQ PD_ENQ_LAST;
                        next_pkt <= #TCQ 1;
                    end
                    else begin
                        next_pkt <= #TCQ 0;
                    end
                end
                PD_ENQ_LAST: begin
                    if (pkt_valid) begin
                        cell_num_in_reg <= #TCQ cell_num_in;
                        port_in_reg <= #TCQ port_in;
                        cnt <= # TCQ 1;
                        state <= #TCQ PD_JUDGE;
                        next_pkt <= #TCQ 0;
                        current_rank <= (rank[port_in] > min_rank ? rank[port_in] : min_rank);
                    end
                    else begin
                        cnt <= #TCQ 0;
                        state <= #TCQ IDLE;
                        next_pkt <= #TCQ 1;
                    end
                end
                PD_DROP: begin
                    cnt <= #TCQ cnt + 1;
                    if (cnt == cell_num_in_reg - 1) begin
                        state <= #TCQ PD_DROP_LAST;
                        next_pkt <= #TCQ 1;
                    end
                end
                PD_DROP_LAST: begin
                    if (pkt_valid) begin
                        cell_num_in_reg <= #TCQ cell_num_in;
                        port_in_reg <= #TCQ port_in;
                        cnt <= # TCQ 1;
                        state <= #TCQ PD_JUDGE;
                        next_pkt <= #TCQ 0;
                        current_rank <= (rank[port_in] > min_rank ? rank[port_in] : min_rank);
                    end
                    else begin
                        cnt <= #TCQ 0;
                        state <= #TCQ IDLE;
                        next_pkt <= #TCQ 1;
                    end
                end
                default: begin
                    state <= #TCQ IDLE;
                    cnt <= #TCQ 0;
                    next_pkt <= #TCQ 1;
                end
            endcase
        end
    end

endmodule
