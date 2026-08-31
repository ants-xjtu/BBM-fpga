`timescale 1ns / 1ps

module congestion_manager #(
    parameter PORT_NUM = 8,
    parameter PORT_WIDTH = 3,
    parameter SRAM_ADDR_WIDTH = 12,
    parameter PD_NUM_WIDTH = 32,
    parameter CELL_NUM_WIDTH = 5,
    parameter DRAM_BUCKET_ADDR_WIDTH = 14,
    parameter VOQ_DEPTH_WIDTH = 15,
    parameter PACKED_PD_NUM = 4,
    parameter PD_CELL_NUM = 4,
    parameter PACKED_CELL_NUM = 16,
    parameter LOW_EVICT_TH = 256, // num of cells; 256 cells = 128KB
    parameter AQM_DROP_TH = 1 << 13, // 8k pkts
    parameter TCQ = 1,
    parameter RANK_WIDTH = 16,
    parameter WBUFFER_ADDR_WIDTH = 8,
    parameter integer ROUTE_SRAM_QUOTA = 1,
    parameter integer ROUTE_DRAM_QUOTA = 1
) (
    // debug
    output [SRAM_ADDR_WIDTH:0] d_drop_th,
    output [SRAM_ADDR_WIDTH:0] d_evict_th,
    // clock and reset
    input clk,
    input rst_n,
    // counters
    // pkt num
    output [PD_NUM_WIDTH-1:0] total_pkt, // total numbers of pkts entered switch
    output [PD_NUM_WIDTH-1:0] accepted_pkt, // total numbers of accepted pkts
    output [PD_NUM_WIDTH-1:0] dropped_pkt [0:PORT_NUM-1], // total numbers of dropped pkts
    output [PD_NUM_WIDTH-1:0] total_dropped_pkt,
    // output [PD_NUM_WIDTH-1:0] sram_buffered_pkt, // numbers of pkts buffered in sram
    // output [PD_NUM_WIDTH-1:0] dram_buffered_pkt, // numbers of pkts buffered in dram
    output [31:0] sram_usage,
    output [31:0] dram_usage,
    // cell num
    output [SRAM_ADDR_WIDTH:0] free_sram_cells,
    // voq info
    output [SRAM_ADDR_WIDTH-1:0] sram_voq_len [0:PORT_NUM-1], // numbered as cells
    output [VOQ_DEPTH_WIDTH-1:0] voq_len [0:PORT_NUM-1], // numbered as cells
    output [VOQ_DEPTH_WIDTH-1:0] dram_voq_len [0:PORT_NUM-1], // numbered as cells
    output voq_state [0:PORT_NUM-1],
    // sram enqueue
    input sram_enqueue,
    input sram_write_en,
    input [PORT_WIDTH-1:0] sram_enqueue_port,
    // sram dequeue
    input sram_dequeue,
    input sram_read_en,
    input [PORT_WIDTH-1:0] sram_dequeue_port,
    input sram_dequeue_to_dram,
    // dram enqueue
    input dram_enqueue,
    input dram_write_en,
    input [PORT_WIDTH-1:0] dram_enqueue_port,
    // dram dequeue
    input dram_dequeue,
    input dram_read_en,
    input [PORT_WIDTH-1:0] dram_dequeue_port,
    // cell control
    input pkt_drop,
    // admission control
    input admission_request,
    input [CELL_NUM_WIDTH-1:0] admission_cell_num,
    input [PORT_WIDTH-1:0] admission_port,
    output reg [1:0] admission_grant_map [0:PORT_NUM-1],
    // current rank inputs and output
    input [WBUFFER_ADDR_WIDTH:0] wbuffer_usage,
    input [RANK_WIDTH-1:0] min_rank,
    input [RANK_WIDTH-1:0] median_rank,
    output reg [RANK_WIDTH-1:0] current_rank,
    // current rank
    output reg [RANK_WIDTH-1:0] step [0:PORT_NUM-1],
    // start signal
    output reg running
);

    localparam MAX_CELL_NUM = 1 << SRAM_ADDR_WIDTH;
    localparam MAX_DRAM_BUCKET_NUM = 1 << DRAM_BUCKET_ADDR_WIDTH;
    localparam [WBUFFER_ADDR_WIDTH:0] MAX_WBUFFER_CELLS =
        1 << WBUFFER_ADDR_WIDTH;
    localparam integer ROUTE_TOTAL_QUOTA =
        ROUTE_SRAM_QUOTA + ROUTE_DRAM_QUOTA;
    localparam integer ROUTE_PHASE_WIDTH =
        (ROUTE_TOTAL_QUOTA <= 1) ? 1 : $clog2(ROUTE_TOTAL_QUOTA);
    localparam [ROUTE_PHASE_WIDTH-1:0] ROUTE_DRAM_QUOTA_CONST =
        ROUTE_DRAM_QUOTA;
    localparam [ROUTE_PHASE_WIDTH-1:0] ROUTE_LAST_PHASE =
        ROUTE_TOTAL_QUOTA - 1;

    initial begin
        if ((ROUTE_SRAM_QUOTA < 1) || (ROUTE_DRAM_QUOTA < 1) ||
            (ROUTE_TOTAL_QUOTA < 2)) begin
            $error("Route quotas must be positive and have a valid total");
            $fatal;
        end
    end

    integer i, j;

    reg sram_only_flags [0:PORT_NUM-1];

    always @(posedge clk) begin
        if (~rst_n) begin
            for (i = 0; i < PORT_NUM; i++) begin
                sram_only_flags[i] <= #TCQ 0; 
            end
        end
        else begin
            // todo: set sram only flag
            // sram_only_flags[0] <= #TCQ 1;
        end
    end

    // internal counters
    // need reset
    reg [PD_NUM_WIDTH-1:0] accepted_pkt_reg;
    reg [PD_NUM_WIDTH-1:0] dropped_pkt_reg [0:PORT_NUM-1];
    reg [PD_NUM_WIDTH-1:0] total_dropped_pkt_reg;
    // reg [PD_NUM_WIDTH-1:0] buffered_pkt_sram_reg;
    // reg [PD_NUM_WIDTH-1:0] buffered_pkt_dram_reg;

    reg [SRAM_ADDR_WIDTH-1:0] sram_voq_len_reg [0:PORT_NUM-1];
    reg [VOQ_DEPTH_WIDTH-1:0] voq_len_reg [0:PORT_NUM-1];
    reg [VOQ_DEPTH_WIDTH-1:0] dram_voq_len_reg [0:PORT_NUM-1];
    reg voq_state_reg [0:PORT_NUM-1];
    // Each CONGEST episode starts with ROUTE_DRAM_QUOTA DRAM packets,
    // followed by ROUTE_SRAM_QUOTA SRAM packets. STABLE resets the phase.
    reg [ROUTE_PHASE_WIDTH-1:0] route_phase [0:PORT_NUM-1];
    wire [PORT_NUM-1:0] voq_state_reg_flat;
    generate
        genvar kk;
        for (kk = 0; kk < PORT_NUM; kk = kk + 1) begin
            assign voq_state_reg_flat[kk] = voq_state_reg[kk];
        end
    endgenerate
    
    reg [SRAM_ADDR_WIDTH+2:0] free_sram_cells_reg;
    reg [31:0] dram_usage_reg; // # of cells

    assign sram_usage = MAX_CELL_NUM - free_sram_cells_reg;
    assign dram_usage = dram_usage_reg;

    // sram enqueue
    reg sram_write_en_reg [0:PORT_NUM-1];
    reg sram_alloc;
    // sram dequeue
    reg sram_dequeue_reg;
    reg sram_read_en_reg [0:PORT_NUM-1]; // sram dequeue to port tx
    reg sram_evict_en_reg [0:PORT_NUM-1]; // sram dequeue to dram
    reg sram_free;
    // dram enqueue
    // reg dram_enqueue_reg;
    // dram dequeue
    reg dram_dequeue_reg;
    reg dram_read_en_reg [0:PORT_NUM-1];
    reg [PORT_WIDTH-1:0] dram_dequeue_port_reg;
    // pkt drop
    reg pkt_drop_reg;
    reg [PORT_WIDTH-1:0] pkt_drop_port_reg;
    // dram enqueue
    reg dram_enqueue_reg;
    reg dram_write_en_reg [0:PORT_NUM-1];
    reg dram_alloc;


    always @(posedge clk) begin
        if (~rst_n) begin
            for (i = 0; i < PORT_NUM; i++) begin
                sram_write_en_reg[i] <= #TCQ 0;
            end
        end
        else begin
            for (i = 0; i < PORT_NUM; i++) begin
                if (sram_write_en && (i == sram_enqueue_port)) begin
                    sram_write_en_reg[i] <= #TCQ 1;
                end
                else begin
                    sram_write_en_reg[i] <= #TCQ 0;
                end
            end
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            dram_enqueue_reg <= #TCQ 0;
        end
        else begin
            dram_enqueue_reg <= #TCQ dram_enqueue;
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            for (i = 0; i < PORT_NUM; i++) begin
                dram_write_en_reg[i] <= #TCQ 0;
            end
        end
        else begin
            for (i = 0; i < PORT_NUM; i++) begin
                if (dram_write_en && (i == dram_enqueue_port)) begin
                    dram_write_en_reg[i] <= #TCQ 1;
                end
                else begin
                    dram_write_en_reg[i] <= #TCQ 0;
                end
            end
        end
    end

    always @(*) begin
        sram_alloc = 0;
        for (i = 0; i < PORT_NUM; i++) begin
            sram_alloc |= sram_write_en_reg[i];
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            sram_dequeue_reg <= 0;
        end
        else begin
            sram_dequeue_reg <= sram_dequeue;
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            for (i = 0; i < PORT_NUM; i++) begin
                sram_read_en_reg[i] <= #TCQ 0;
            end
        end
        else begin
            for (i = 0; i < PORT_NUM; i++) begin
                if (sram_read_en && (i == sram_dequeue_port) && (~sram_dequeue_to_dram)) begin
                    sram_read_en_reg[i] <= #TCQ 1;
                end
                else begin
                    sram_read_en_reg[i] <= #TCQ 0;
                end
            end
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            for (i = 0; i < PORT_NUM; i++) begin
                sram_evict_en_reg[i] <= #TCQ 0;
            end
        end
        else begin
            for (i = 0; i < PORT_NUM; i++) begin
                if (sram_read_en && (i == sram_dequeue_port) && sram_dequeue_to_dram) begin
                    sram_evict_en_reg[i] <= #TCQ 1;
                end
                else begin
                    sram_evict_en_reg[i] <= #TCQ 0;
                end
            end
        end
    end

    always @(*) begin
        sram_free = 0;
        for (i = 0; i < PORT_NUM; i++) begin
            sram_free |= (sram_read_en_reg[i] || sram_evict_en_reg[i]);
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            dram_dequeue_reg <= 0;
        end
        else begin
            dram_dequeue_reg <= dram_dequeue;
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            dram_usage_reg <= 0;
        end
        else begin
            if (dram_enqueue_reg && !dram_dequeue_reg) begin
                dram_usage_reg <= dram_usage_reg + PACKED_CELL_NUM;
            end
            else if (!dram_enqueue_reg && dram_dequeue_reg) begin
                dram_usage_reg <= dram_usage_reg - PACKED_CELL_NUM;
            end
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            for (i = 0; i < PORT_NUM; i++) begin
                dram_read_en_reg[i] <= #TCQ 0;
            end
        end
        else begin
            for (i = 0; i < PORT_NUM; i++) begin
                if (dram_read_en && (i == dram_dequeue_port)) begin
                    dram_read_en_reg[i] <= #TCQ 1;
                end
                else begin
                    dram_read_en_reg[i] <= #TCQ 0;
                end
            end
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            pkt_drop_reg <= 0;
            pkt_drop_port_reg <= 0;
        end
        else begin
            pkt_drop_reg <= pkt_drop;
            if (pkt_drop) begin
                pkt_drop_port_reg <= sram_enqueue_port;
            end
        end
    end

    // output
    assign total_pkt = accepted_pkt_reg + total_dropped_pkt_reg;
    assign accepted_pkt = accepted_pkt_reg;
    assign dropped_pkt = dropped_pkt_reg;
    // assign sram_buffered_pkt = buffered_pkt_sram_reg;
    // assign dram_buffered_pkt = buffered_pkt_dram_reg;
    assign total_dropped_pkt = total_dropped_pkt_reg;

    assign free_sram_cells = free_sram_cells_reg;

    assign sram_voq_len = sram_voq_len_reg;
    assign voq_len = voq_len_reg;
    assign dram_voq_len = dram_voq_len_reg;
    assign voq_state = voq_state_reg;

    always @(posedge clk) begin
        if (~rst_n) begin
            running <= #TCQ 0;
        end
        else begin
            running <= #TCQ 1;
        end
    end

    // admission control
    wire [SRAM_ADDR_WIDTH+2:0] drop_th = free_sram_cells_reg + free_sram_cells_reg;

    // evict control
    localparam STABLE = 1'b0;
    localparam CONGEST = 1'b1;

    // Shared proactive DT evict table. Each entry stores the right-shift
    // amount used to apply alpha to the current number of free SRAM cells:
    // 0 -> alpha = 1, 1 -> alpha = 1/2, 2 -> alpha = 1/4.
    (* rom_style = "distributed" *) reg [1:0] dt_evict_th_table [0:255];
    integer dt_table_idx;

    initial begin
        for (dt_table_idx = 0; dt_table_idx < 256; dt_table_idx = dt_table_idx + 1) begin
            dt_evict_th_table[dt_table_idx] = 2'd0;
        end
        for (dt_table_idx = 16; dt_table_idx < 32; dt_table_idx = dt_table_idx + 1) begin
            dt_evict_th_table[dt_table_idx] = 2'd2;
        end
        for (dt_table_idx = 32; dt_table_idx < 96; dt_table_idx = dt_table_idx + 1) begin
            dt_evict_th_table[dt_table_idx] = 2'd1;
        end
    end

    // debug
    assign d_drop_th = drop_th;
    assign d_evict_th = LOW_EVICT_TH;

    localparam [1:0] AQM_DROP = 2'b00;
    localparam [1:0] DT_DROP  = 2'b01;
    localparam [1:0] ENQ_SRAM = 2'b10;
    localparam [1:0] ENQ_DRAM = 2'b11;

    reg [RANK_WIDTH-1:0] rank [0:PORT_NUM-1];

    wire [RANK_WIDTH-1:0] request_rank =
        (rank[admission_port] > min_rank) ?
            rank[admission_port] : min_rank;
    wire [VOQ_DEPTH_WIDTH:0] request_voq_len =
        {1'b0, voq_len_reg[admission_port]} + admission_cell_num;
    wire [SRAM_ADDR_WIDTH:0] request_sram_voq_len =
        {1'b0, sram_voq_len_reg[admission_port]} + admission_cell_num;
    wire [WBUFFER_ADDR_WIDTH:0] request_wbuffer_usage =
        wbuffer_usage + admission_cell_num;
    wire request_aqm_drop =
        (request_voq_len > AQM_DROP_TH * PD_CELL_NUM);
    wire request_sram_full = (free_sram_cells_reg < admission_cell_num);
    wire request_dt_drop = (request_sram_voq_len > drop_th);
    wire request_sram_admit = ~request_sram_full && ~request_dt_drop;
    wire request_dram_admit =
        (request_wbuffer_usage <= MAX_WBUFFER_CELLS);
    wire request_route_to_sram =
        (route_phase[admission_port] >= ROUTE_DRAM_QUOTA_CONST);
    wire [1:0] request_decision =
        request_aqm_drop ? AQM_DROP :
        (voq_state_reg[admission_port] == STABLE) ?
            (request_sram_admit ? ENQ_SRAM : DT_DROP) :
        request_route_to_sram ?
            (request_sram_admit ? ENQ_SRAM : DT_DROP) :
            (request_dram_admit ? ENQ_DRAM : DT_DROP);
    wire request_accepted =
        (request_decision == ENQ_SRAM) || (request_decision == ENQ_DRAM);

    // Route only after a VOQ has entered CONGEST. Dropped packets do not
    // advance the phase, preserving the configured admitted-packet ratio.
    always @(posedge clk) begin
        if (~rst_n) begin
            for (i = 0; i < PORT_NUM; i++) begin
                route_phase[i] <= #TCQ 0;
            end
        end
        else begin
            for (i = 0; i < PORT_NUM; i++) begin
                if (voq_state_reg[i] == STABLE) begin
                    route_phase[i] <= #TCQ 0;
                end
                else if (admission_request && (admission_port == i) &&
                         request_accepted) begin
                    if (route_phase[i] == ROUTE_LAST_PHASE) begin
                        route_phase[i] <= #TCQ 0;
                    end
                    else begin
                        route_phase[i] <= #TCQ route_phase[i] + 1'b1;
                    end
                end
            end
        end
    end

    // Rank is maintained once per admitted DRAM packet request.  A VOQ that
    // has become empty resets its rank; SRAM admissions do not advance it.
    always @(posedge clk) begin
        if (~rst_n) begin
            current_rank <= #TCQ 0;
            for (i = 0; i < PORT_NUM; i++) begin
                rank[i] <= #TCQ 0;
            end
        end
        else begin
            for (i = 0; i < PORT_NUM; i++) begin
                if (voq_len_reg[i] == 0) begin
                    rank[i] <= #TCQ 0;
                end
            end

            if (admission_request) begin
                current_rank <= #TCQ request_rank;
                if (request_decision == ENQ_DRAM) begin
                    rank[admission_port] <= #TCQ
                        request_rank + step[admission_port];
                end
            end
        end
    end

    // The map is now a per-port copy of the final four-way decision.  Keep
    // non-requested ports at AQM_DROP so 2'b00 cannot be mistaken for ADMIT.
    always @(posedge clk) begin
        if (~rst_n) begin
            for (i = 0; i < PORT_NUM; i++) begin
                admission_grant_map[i] <= #TCQ AQM_DROP;
            end
        end
        else begin
            if (admission_request) begin
                for (i = 0; i < PORT_NUM; i++) begin
                    if (admission_port == i) begin
                        admission_grant_map[i] <= #TCQ request_decision;
                    end
                    else begin
                        admission_grant_map[i] <= #TCQ AQM_DROP;
                    end
                end
            end
        end
    end

    // evict control
    always @(posedge clk) begin
        if (~rst_n) begin
            for(i = 0; i < PORT_NUM; i++) begin
                voq_state_reg[i] <= #TCQ STABLE;
            end
        end
        else begin
            for(i = 0; i < PORT_NUM; i++) begin
                if (voq_state_reg[i] == STABLE && !sram_only_flags[i]) begin
                    // stable -> congest
                    if (voq_len_reg[i] > LOW_EVICT_TH) begin
                        voq_state_reg[i] <= #TCQ CONGEST;
                    end
                end
                else if (voq_state_reg[i] == CONGEST) begin
                    // congest -> stable
                    if (voq_len_reg[i] <= LOW_EVICT_TH) begin
                        voq_state_reg[i] <= #TCQ STABLE;
                    end
                end
            end
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            accepted_pkt_reg <= #TCQ 0;
        end
        else begin
            if (admission_request && request_accepted) begin
                accepted_pkt_reg <= #TCQ accepted_pkt_reg + 1;
            end
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            for (i = 0; i < PORT_NUM; i++) begin
                dropped_pkt_reg[i] <= #TCQ 0;
            end
            total_dropped_pkt_reg <= #TCQ 0;
        end
        else begin
            if (pkt_drop_reg) begin
                total_dropped_pkt_reg <= #TCQ total_dropped_pkt_reg + 1;
                dropped_pkt_reg[pkt_drop_port_reg] <= #TCQ dropped_pkt_reg[pkt_drop_port_reg] + 1;
            end
        end
    end

    // always @(posedge clk) begin
    //     if (~rst_n) begin
    //         buffered_pkt_sram_reg <= #TCQ 0;
    //     end
    //     else begin
    //         if (sram_enqueue && (~sram_dequeue)) begin
    //             buffered_pkt_sram_reg <= #TCQ buffered_pkt_sram_reg + 1;
    //         end
    //         else if ((~sram_enqueue) && sram_dequeue) begin
    //             buffered_pkt_sram_reg <= #TCQ buffered_pkt_sram_reg - 1;
    //         end
    //     end
    // end

    // always @(posedge clk) begin
    //     if (~rst_n) begin
    //         buffered_pkt_dram_reg <= #TCQ 0;
    //     end
    //     else begin
    //         if (dram_enqueue && (~dram_dequeue)) begin
    //             buffered_pkt_dram_reg <= #TCQ buffered_pkt_dram_reg + PACKED_PD_NUM;
    //         end
    //         else if ((~dram_enqueue) && dram_dequeue) begin
    //             buffered_pkt_dram_reg <= #TCQ buffered_pkt_dram_reg - PACKED_PD_NUM;
    //         end
    //     end
    // end

    always @(posedge clk) begin
        if (~rst_n) begin
            free_sram_cells_reg <= #TCQ MAX_CELL_NUM;
        end
        else begin
            if (sram_alloc && sram_free) begin
                free_sram_cells_reg <= #TCQ free_sram_cells_reg;
            end
            else if (sram_alloc) begin
                free_sram_cells_reg <= #TCQ free_sram_cells_reg - 1; 
            end
            else if (sram_free) begin
                free_sram_cells_reg <= #TCQ free_sram_cells_reg + 1;
            end
        end
    end

    // sram voq depth control
    always @(posedge clk) begin
        if (~rst_n) begin
            for (i = 0; i < PORT_NUM; i++) begin
                sram_voq_len_reg[i] <= #TCQ 0;
            end
        end
        else begin
            for (i = 0; i < PORT_NUM; i++) begin
                if (sram_write_en_reg[i] && ~sram_read_en_reg[i] && ~sram_evict_en_reg[i]) begin
                    sram_voq_len_reg[i] <= #TCQ sram_voq_len_reg[i] + 1;
                end
                else if (~sram_write_en_reg[i] && (sram_read_en_reg[i] || sram_evict_en_reg[i])) begin
                    sram_voq_len_reg[i] <= #TCQ sram_voq_len_reg[i] - 1;
                end
            end
        end
    end

    always @(*) begin
        for (i = 0; i < PORT_NUM; i++) begin
            dram_voq_len_reg[i] = voq_len_reg[i] - sram_voq_len_reg[i];
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            for (i = 0; i < PORT_NUM; i++) begin
                voq_len_reg[i] <= #TCQ 0;
            end
        end
        else begin
            for (i = 0; i < PORT_NUM; i++) begin
                if ((sram_write_en_reg[i] || dram_write_en_reg[i]) && ~sram_read_en_reg[i] && ~dram_read_en_reg[i]) begin
                    voq_len_reg[i] <= #TCQ voq_len_reg[i] + 1;
                end
                else if (~sram_write_en_reg[i] && ~dram_write_en_reg[i] && (sram_read_en_reg[i] || dram_read_en_reg[i])) begin
                    voq_len_reg[i] <= #TCQ voq_len_reg[i] - 1;
                end
            end
        end
    end

    reg [RANK_WIDTH-1:0] lambda [0:PORT_NUM-1];
    reg [RANK_WIDTH-1:0] mu [0:PORT_NUM-1];

    // Shared BBM step lookup table. Address 0 handles lambda <= mu, while
    // addresses 1 through 127 directly represent lambda - mu.
    (* rom_style = "distributed" *) reg [7:0] step_lut [0:127];

    initial begin
        $readmemh("bbm_step.mem", step_lut);
    end

    localparam thes = 127;

    always @(posedge clk) begin
        if(~rst_n) begin
            for (i = 0; i < PORT_NUM; i++) begin
                lambda[i] <= 0;
                mu[i] <= 0;
                step[i] <= 0;
            end
        end
        else begin
            for (i = 0; i < PORT_NUM; i++) begin
                if ((mu[i] + lambda[i]) < thes) begin
                    if (sram_write_en_reg[i] || dram_write_en_reg[i]) begin
                        lambda[i] <= lambda[i] + 1;
                    end
                    if (sram_read_en_reg[i] || dram_read_en_reg[i]) begin
                        mu[i] <= mu[i] + 1;
                    end
                end
                else begin
                    if (lambda[i] <= mu[i]) begin
                        step[i] <= #TCQ step_lut[0];
                    end
                    else begin
                        step[i] <= #TCQ step_lut[lambda[i] - mu[i]];
                    end

                    // Events observed while updating step start the next
                    // measurement window instead of being discarded.
                    lambda[i] <= #TCQ (sram_write_en_reg[i] || dram_write_en_reg[i]);
                    mu[i] <= #TCQ (sram_read_en_reg[i] || dram_read_en_reg[i]);
                end
            end
        end
    end

endmodule
