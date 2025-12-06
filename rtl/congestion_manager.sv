`timescale 1ns / 1ps

module congestion_manager #(
    parameter PORT_NUM = 8,
    parameter PORT_WIDTH = 3,
    parameter SRAM_ADDR_WIDTH = 12,
    parameter PD_NUM_WIDTH = 64,
    parameter CELL_NUM_WIDTH = 5,
    parameter DRAM_BUCKET_ADDR_WIDTH = 16,
    parameter VOQ_DEPTH_WIDTH = 20,
    parameter PACKED_PD_NUM = 10,
    parameter STOP_EVICT_TH = 64, // num of cells
    parameter TCQ = 1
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
    output [PD_NUM_WIDTH-1:0] dropped_pkt, // total numbers of dropped pkts
    output [PD_NUM_WIDTH-1:0] sram_buffered_pkt, // numbers of pkts buffered in sram
    output [PD_NUM_WIDTH-1:0] dram_buffered_pkt, // numbers of pkts buffered in dram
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
    output reg admission_grant_map [0:PORT_NUM-1],
    // start signal
    output reg running
);

    localparam MAX_CELL_NUM = 1 << SRAM_ADDR_WIDTH;
    localparam MAX_DRAM_BUCKET_NUM = 1 << DRAM_BUCKET_ADDR_WIDTH;

    integer i;

    // internal counters
    // need reset
    reg [PD_NUM_WIDTH-1:0] accepted_pkt_reg;
    reg [PD_NUM_WIDTH-1:0] dropped_pkt_reg;
    reg [PD_NUM_WIDTH-1:0] buffered_pkt_sram_reg;
    reg [PD_NUM_WIDTH-1:0] buffered_pkt_dram_reg;

    reg [SRAM_ADDR_WIDTH-1:0] sram_voq_len_reg [0:PORT_NUM-1];
    reg [VOQ_DEPTH_WIDTH-1:0] voq_len_reg [0:PORT_NUM-1];
    reg [VOQ_DEPTH_WIDTH-1:0] dram_voq_len_reg [0:PORT_NUM-1];
    reg voq_state_reg [0:PORT_NUM-1];
    
    reg [SRAM_ADDR_WIDTH:0] free_sram_cells_reg;

    // output
    assign total_pkt = accepted_pkt_reg + dropped_pkt_reg;
    assign accepted_pkt = accepted_pkt_reg;
    assign dropped_pkt = dropped_pkt_reg;
    assign sram_buffered_pkt = buffered_pkt_sram_reg;
    assign dram_buffered_pkt = buffered_pkt_dram_reg;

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
    localparam DROP = 1'b0;
    localparam ADMIT = 1'b1;

    wire [SRAM_ADDR_WIDTH:0] drop_th = free_sram_cells_reg;

    // evict control
    localparam STABLE = 1'b0;
    localparam CONGEST = 1'b1;

    wire [SRAM_ADDR_WIDTH:0] evict_th = (free_sram_cells_reg >> 1) + (free_sram_cells_reg >> 2);

    // debug
    assign d_drop_th = drop_th;
    assign d_evict_th = evict_th;

    // DT
    always @(posedge clk) begin
        if (~rst_n) begin
            for (i = 0; i < PORT_NUM; i++) begin
                admission_grant_map[i] <= #TCQ DROP;
            end
        end
        else begin
            if (admission_request) begin
                for (i = 0; i < PORT_NUM; i++) begin
                    if (admission_port == i) begin
                        if (free_sram_cells <= admission_cell_num) begin
                            // no enough space
                            admission_grant_map[admission_port] <= #TCQ DROP;
                        end
                        else if (sram_voq_len[admission_port] + admission_cell_num > drop_th) begin
                            // DT drop, alpha = 1
                            admission_grant_map[admission_port] <= #TCQ DROP;
                        end
                        else begin
                            // DT admit
                            admission_grant_map[admission_port] <= #TCQ ADMIT;
                        end
                    end
                    else begin
                        admission_grant_map[i] <= #TCQ 0;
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
                if (voq_state_reg[i] == STABLE) begin
                    // stable -> congest
                    if (sram_voq_len[i] > evict_th) begin
                        // DT, aplha = 3 / 4
                        voq_state_reg[i] <= #TCQ CONGEST;
                    end
                end
                else begin
                    // congest -> stable
                    if (voq_len_reg[i] < STOP_EVICT_TH) begin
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
            if (sram_enqueue) begin
                accepted_pkt_reg <= #TCQ accepted_pkt_reg + 1;
            end
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            dropped_pkt_reg <= #TCQ 0;
        end
        else begin
            if (pkt_drop) begin
                dropped_pkt_reg <= #TCQ dropped_pkt_reg + 1;
            end
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            buffered_pkt_sram_reg <= #TCQ 0;
        end
        else begin
            if (sram_enqueue && (~sram_dequeue)) begin
                buffered_pkt_sram_reg <= #TCQ buffered_pkt_sram_reg + 1;
            end
            else if ((~sram_enqueue) && sram_dequeue) begin
                buffered_pkt_sram_reg <= #TCQ buffered_pkt_sram_reg - 1;
            end
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            buffered_pkt_dram_reg <= #TCQ 0;
        end
        else begin
            if (dram_enqueue && (~dram_dequeue)) begin
                buffered_pkt_dram_reg <= #TCQ buffered_pkt_dram_reg + PACKED_PD_NUM;
            end
            else if ((~dram_enqueue) && dram_dequeue) begin
                buffered_pkt_dram_reg <= #TCQ buffered_pkt_dram_reg - PACKED_PD_NUM;
            end
        end
    end

    // sram voq depth control
    always @(posedge clk) begin
        if (~rst_n) begin
            free_sram_cells_reg <= #TCQ MAX_CELL_NUM;
            for (i = 0; i < PORT_NUM; i++) begin
                sram_voq_len_reg[i] <= #TCQ 0;
            end
        end
        else begin
            if (sram_write_en && sram_read_en) begin
                free_sram_cells_reg <= #TCQ free_sram_cells_reg;
                if (sram_enqueue_port != sram_dequeue_port) begin
                    // increase both sram voq and voq length
                    sram_voq_len_reg[sram_enqueue_port] <= #TCQ sram_voq_len_reg[sram_enqueue_port] + 1;
                    // decrease sram voq length
                    sram_voq_len_reg[sram_dequeue_port] <= #TCQ sram_voq_len_reg[sram_dequeue_port] - 1;
                    // if state is stable, decrease voq length too
                end
            end
            else if (sram_write_en) begin
                free_sram_cells_reg <= #TCQ free_sram_cells_reg - 1;
                // increase both sram voq and voq length
                sram_voq_len_reg[sram_enqueue_port] <= #TCQ sram_voq_len_reg[sram_enqueue_port] + 1;
            end
            else if (sram_read_en) begin
                free_sram_cells_reg <= #TCQ free_sram_cells_reg + 1;
                // decrease sram voq length
                sram_voq_len_reg[sram_dequeue_port] <= #TCQ sram_voq_len_reg[sram_dequeue_port] - 1;
            end
        end
    end

    // dram voq depth control
    always @(posedge clk) begin
        if (~rst_n) begin
            for (i = 0; i < PORT_NUM; i++) begin
                dram_voq_len_reg[i] <= #TCQ 0;    
            end
        end
        else begin
            if (dram_write_en && dram_read_en) begin
                if (dram_enqueue_port != dram_dequeue_port) begin
                    dram_voq_len_reg[dram_enqueue_port] <= #TCQ dram_voq_len_reg[dram_enqueue_port] + 1;
                    dram_voq_len_reg[dram_dequeue_port] <= #TCQ dram_voq_len_reg[dram_dequeue_port] - 1;
                end
            end
            else if (dram_write_en) begin
                dram_voq_len_reg[dram_enqueue_port] <= #TCQ dram_voq_len_reg[dram_enqueue_port] + 1;
            end
            else if (dram_read_en) begin
                dram_voq_len_reg[dram_dequeue_port] <= #TCQ dram_voq_len_reg[dram_dequeue_port] - 1;
            end
        end
    end

    // voq total length control
    always @(posedge clk) begin
        if (~rst_n) begin
            for (i = 0; i < PORT_NUM; i++) begin
                voq_len_reg[i] <= #TCQ 0;
            end
        end
        else begin
            if (sram_write_en) begin
                if (sram_read_en) begin
                    if (~sram_dequeue_to_dram) begin
                        // need dequeue voq
                        // both sram enqueue and dequeue
                        if (sram_enqueue_port != sram_dequeue_port) begin
                            // both dequeue and enqueue, but different port
                            voq_len_reg[sram_enqueue_port] <= #TCQ voq_len_reg[sram_enqueue_port] + 1;
                            voq_len_reg[sram_dequeue_port] <= #TCQ voq_len_reg[sram_dequeue_port] - 1;
                        end
                    end
                    else begin
                        // only enqueue
                        voq_len_reg[sram_enqueue_port] <= #TCQ voq_len_reg[sram_enqueue_port] + 1;
                    end
                end
                else if (dram_read_en) begin
                    // need dequeue voq
                    if (sram_enqueue_port != dram_dequeue_port) begin
                        // both dequeue and enqueue, but different port
                        voq_len_reg[sram_enqueue_port] <= #TCQ voq_len_reg[sram_enqueue_port] + 1;
                        voq_len_reg[dram_dequeue_port] <= #TCQ voq_len_reg[dram_dequeue_port] - 1;
                    end
                end
                else begin
                    // only enqueue
                    voq_len_reg[sram_enqueue_port] <= #TCQ voq_len_reg[sram_enqueue_port] + 1;
                end
            end
            else begin
                if (sram_read_en && ~sram_dequeue_to_dram) begin
                    // dequeue from sram to port
                    voq_len_reg[sram_dequeue_port] <= #TCQ voq_len_reg[sram_dequeue_port] - 1;
                end
                else if (dram_read_en) begin
                    // dequeue from dram to port
                    voq_len_reg[dram_dequeue_port] <= #TCQ voq_len_reg[dram_dequeue_port] - 1;
                end
            end
        end
    end

endmodule