`timescale 1ns / 1ps

module congestion_manager #(
    parameter PORT_NUM = 16,
    parameter PORT_WIDTH = 4,
    parameter SRAM_ADDR_WIDTH = 12,
    parameter PD_NUM_WIDTH = 64,
    parameter CELL_NUM_WIDTH = 5,
    parameter DRAM_BUCKET_ADDR_WIDTH = 16,
    parameter CONGEST_HIGH_TH = 3072,
    parameter CONGEST_LOW_TH = 512,
    parameter TCQ = 1
) (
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
    // dram bucket num
    output [DRAM_BUCKET_ADDR_WIDTH:0] free_dram_buckets,
    // queue
    output [SRAM_ADDR_WIDTH:0] sram_voq_len [0:PORT_NUM-1], // numbered as cells
    output reg sram_voq_enter_congest_state [0:PORT_NUM-1],
    output reg sram_voq_remove_congest_state [0:PORT_NUM-1],
    // control signal
    input sram_enqueue,
    input [PORT_WIDTH-1:0] sram_enqueue_port,
    input [CELL_NUM_WIDTH-1:0] sram_enqueue_cell_num,
    input sram_dequeue,
    input [PORT_WIDTH-1:0] sram_dequeue_port,
    input [CELL_NUM_WIDTH-1:0] sram_dequeue_cell_num,
    input dram_enqueue,
    input [CELL_NUM_WIDTH-1:0] dram_enqueue_packed_pkt_num,
    input dram_dequeue,
    input [CELL_NUM_WIDTH-1:0] dram_dequeue_packed_pkt_num,
    input pkt_drop,
    input sram_write_en,
    input sram_read_en,
    input alloc_dram_bucket,
    input free_dram_bucket,
    // start signal
    output reg running
);

    localparam MAX_CELL_NUM = 1 << SRAM_ADDR_WIDTH;
    localparam MAX_DRAM_BUCKET_NUM = 1 << DRAM_BUCKET_ADDR_WIDTH;

    // // reset tree
    // (* keep = "true" *) reg rst_accepted_pkt_n = 0;
    // (* keep = "true" *) reg rst_dropped_pkt_n = 0;
    // (* keep = "true" *) reg rst_buffered_pkt_sram_n = 0;
    // (* keep = "true" *) reg rst_buffered_pkt_dram_n = 0;
    // (* keep = "true" *) reg rst_sram_voq_len_n [0:PORT_NUM-1] = '{default: 0};
    // (* keep = "true" *) reg rst_free_sram_cells_n = 0;
    // (* keep = "true" *) reg rst_free_dram_buckets_n = 0;
    // (* keep = "true" *) reg rst_int_n = 0;

    integer i;
    // always @(posedge clk) begin
    //     rst_accepted_pkt_n <= #TCQ rst_n;
    //     rst_dropped_pkt_n <= #TCQ rst_n;
    //     rst_buffered_pkt_sram_n <= #TCQ rst_n;
    //     rst_buffered_pkt_dram_n <= #TCQ rst_n;
    //     rst_free_sram_cells_n <= #TCQ rst_n;
    //     rst_free_dram_buckets_n <= #TCQ rst_n;
    //     for (i = 0; i < PORT_NUM; i++) begin
    //         rst_sram_voq_len_n[i] <= #TCQ rst_n;
    //     end
    //     rst_int_n <= #TCQ rst_n;
    // end

    // internal counters
    // need reset
    reg [PD_NUM_WIDTH-1:0] accepted_pkt_reg;
    reg [PD_NUM_WIDTH-1:0] dropped_pkt_reg;
    reg [PD_NUM_WIDTH-1:0] buffered_pkt_sram_reg;
    reg [PD_NUM_WIDTH-1:0] buffered_pkt_dram_reg;
    reg [SRAM_ADDR_WIDTH:0] sram_voq_len_reg [0:PORT_NUM-1];
    reg [SRAM_ADDR_WIDTH:0] free_sram_cells_reg;
    reg [DRAM_BUCKET_ADDR_WIDTH:0] free_dram_buckets_reg;

    // outputs
    assign total_pkt = accepted_pkt_reg + dropped_pkt_reg;
    assign accepted_pkt = accepted_pkt_reg;
    assign dropped_pkt = dropped_pkt_reg;
    assign sram_buffered_pkt = buffered_pkt_sram_reg;
    assign dram_buffered_pkt = buffered_pkt_dram_reg;

    assign free_sram_cells = free_sram_cells_reg;
    assign sram_voq_len = sram_voq_len_reg;
    assign free_dram_buckets = free_dram_buckets_reg;

    always @(*) begin
        for (i = 0; i < PORT_NUM; i++) begin
            sram_voq_enter_congest_state[i] = 0;
            sram_voq_remove_congest_state[i] = 0;
            if (sram_voq_len_reg[i] >= CONGEST_HIGH_TH) begin
                sram_voq_enter_congest_state[i] = 1'b1;
            end
            else if (sram_voq_len_reg[i] <= CONGEST_LOW_TH) begin
                sram_voq_remove_congest_state[i] = 1'b1;
            end
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            running <= #TCQ 0;
        end
        // if (~rst_int_n) begin
        //     running <= #TCQ 0;
        // end
        else begin
            running <= #TCQ 1;
        end
    end

    always @(posedge clk) begin
        for (i = 0; i < PORT_NUM; i++) begin
            if (~rst_n) begin
                sram_voq_len_reg[i] <= #TCQ 0;
            end
            // if (~rst_sram_voq_len_n[i]) begin
            //     sram_voq_len_reg[i] <= #TCQ 0;
            // end
            else begin
                if (sram_enqueue && sram_dequeue) begin
                    if (sram_enqueue_port != sram_dequeue_port) begin
                        if (sram_enqueue_port == i) begin
                            sram_voq_len_reg[i] <= #TCQ sram_voq_len_reg[i] + sram_enqueue_cell_num;
                        end
                        if (sram_dequeue_port == i) begin
                            sram_voq_len_reg[i] <= #TCQ sram_voq_len_reg[i] - sram_dequeue_cell_num;
                        end
                    end
                end
                else if (sram_enqueue) begin
                    if (sram_enqueue_port == i) begin
                        sram_voq_len_reg[i] <= #TCQ sram_voq_len_reg[i] + sram_enqueue_cell_num;
                    end
                end
                else if (sram_dequeue) begin
                    if (sram_dequeue_port == i) begin
                        sram_voq_len_reg[i] <= #TCQ sram_voq_len_reg[i] - sram_dequeue_cell_num;
                    end
                end
            end
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            accepted_pkt_reg <= #TCQ 0;
        end
        // if (~rst_accepted_pkt_n) begin
        //     accepted_pkt_reg <= #TCQ 0;
        // end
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
        // if (~rst_dropped_pkt_n) begin
        //     dropped_pkt_reg <= #TCQ 0;
        // end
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
        // if (~rst_buffered_pkt_sram_n) begin
        //     buffered_pkt_sram_reg <= #TCQ 0;
        // end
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
        // if (~rst_buffered_pkt_dram_n) begin
        //     buffered_pkt_dram_reg <= #TCQ 0;
        // end
        else begin
            if (dram_enqueue && (~dram_dequeue)) begin
                buffered_pkt_dram_reg <= #TCQ buffered_pkt_dram_reg + dram_enqueue_packed_pkt_num;
            end
            else if ((~dram_enqueue) && dram_dequeue) begin
                buffered_pkt_dram_reg <= #TCQ buffered_pkt_dram_reg - dram_dequeue_packed_pkt_num;
            end
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            free_sram_cells_reg <= #TCQ MAX_CELL_NUM;
        end
        // if (~rst_free_sram_cells_n) begin
        //     free_sram_cells_reg <= #TCQ MAX_CELL_NUM;
        // end
        else begin
            if (sram_write_en && sram_read_en) begin
                free_sram_cells_reg <= #TCQ free_sram_cells_reg;
            end
            else if (sram_write_en) begin
                free_sram_cells_reg <= #TCQ free_sram_cells_reg - 1;
            end
            else if (sram_read_en) begin
                free_sram_cells_reg <= #TCQ free_sram_cells_reg + 1;
            end
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            free_dram_buckets_reg <= #TCQ MAX_DRAM_BUCKET_NUM;
        end
        // if (~rst_free_dram_buckets_n) begin
        //     free_dram_buckets_reg <= #TCQ MAX_DRAM_BUCKET_NUM;
        // end
        else begin
            if (alloc_dram_bucket && free_dram_bucket) begin
                free_dram_buckets_reg <= #TCQ free_dram_buckets_reg;
            end
            else if (alloc_dram_bucket) begin
                free_dram_buckets_reg <= #TCQ free_dram_buckets_reg - 1;
            end
            else if (free_dram_bucket) begin
                free_dram_buckets_reg <= #TCQ free_dram_buckets_reg + 1;
            end
        end
    end

endmodule