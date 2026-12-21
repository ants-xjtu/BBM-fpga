`timescale 1ns / 1ps

module dram_control_unit #(
    parameter CELL_DATA_WIDTH = 4096,
    parameter CELL_NUM_WIDTH = 5,
    parameter WBUFFER_ADDR_WIDTH = 8,
    parameter PREFETCH_ADDR_WIDTH = 9,
    parameter DRAM_BUCKET_ADDR_WIDTH = 14,
    parameter HBM_ADDR_WIDTH_PER_AXI_PORT = 23,
    parameter BATCH_SIZE = 16,
    parameter DRAM_READ_REQ_FIFO_DEPTH = 512,
    localparam BATCH_PREFETCH_ADDR_WIDTH = PREFETCH_ADDR_WIDTH * BATCH_SIZE,
    localparam REQ_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + 1,
    localparam DRAM_READ_META_WIDTH = PREFETCH_ADDR_WIDTH + DRAM_BUCKET_ADDR_WIDTH + $clog2(BATCH_SIZE),
    parameter TCQ = 1,
    parameter RANK_WIDTH = 16
)(
    // debug
    output d_req_sched_valid,
    output d_req_sched_rd,
    output d_req_sched_type,
    output d_req_checked_valid,
    output d_req_checked_rd,
    output d_req_checked_type,
    output d_req_splitted_valid,
    output d_req_splitted_rd,
    output d_req_splitted_type,
    output d_req_out_valid,
    output d_req_out_rd,
    output d_req_out_type,
    output d_wbuffer_hit,
    output [DRAM_BUCKET_ADDR_WIDTH-1:0] d_tag_lhs,
    output d_tag_lhs_valid,
    output [DRAM_BUCKET_ADDR_WIDTH-1:0] d_tag_rhs,
    output d_tag_rhs_valid,
    output [WBUFFER_ADDR_WIDTH-1:0] d_sched_wbuffer_addr,

    output d_wbuffer_read_en,
    output d_wbuffer_read_rd,
    output d_wbuffer_read_en_reg,
    output d_increase_wbuffer_credit,

    output [15:0] d_wr_req_cnt,

    // output d_req_checked_valid,
    // output d_req_checked_type,
    output [WBUFFER_ADDR_WIDTH-1:0] d_next_wbuffer_addr,
    output [WBUFFER_ADDR_WIDTH-1:0] d_wbuffer_read_addr,
    output [WBUFFER_ADDR_WIDTH-1:0] d_wr_wbuffer_addr,
    output d_alloc_wbuffer,
    output [15:0] d_wbuffer_hit_cnt,
    output [WBUFFER_ADDR_WIDTH:0] d_wbuffer_read_queue_len,
    output [WBUFFER_ADDR_WIDTH+1:0] d_dram_write_queue_len,
    output [$clog2(DRAM_READ_REQ_FIFO_DEPTH):0] d_dram_read_queue_len,
    output [$clog2(DRAM_READ_REQ_FIFO_DEPTH):0] d_wbuffer_read_meta_queue_len,
    output [WBUFFER_ADDR_WIDTH:0] d_wbuffer_read_data_queue_len,
    output [$clog2(DRAM_READ_REQ_FIFO_DEPTH):0] d_dram_read_meta_queue_len,
    output [WBUFFER_ADDR_WIDTH:0] d_dram_read_data_queue_len,
    output [DRAM_BUCKET_ADDR_WIDTH-1:0] d_wr_dram_addr,
    output d_wbuffer_tag_read_en,
    output [WBUFFER_ADDR_WIDTH-1:0] d_wbuffer_tag_read_addr,
    output [DRAM_BUCKET_ADDR_WIDTH-1:0] d_wr_dram_addr_reg,
    output [WBUFFER_ADDR_WIDTH-1:0] d_wr_wbuffer_addr_reg,
    output d_wr_valid_reg,
    output d_wr_en,
    output d_wbuffer_read_data_valid,
    output d_wbuffer_read_data_rd,
    output d_dram_read_data_valid,
    output d_dram_read_data_rd,
    // clock and reset
    input clk,
    input rst_n,
    // wbuffer alloc
    output [WBUFFER_ADDR_WIDTH-1:0] next_wbuffer_addr,
    input alloc_wbuffer,
    // write request
    input [CELL_DATA_WIDTH-1:0] wdata_in,
    input wdata_valid_in,
    input [WBUFFER_ADDR_WIDTH-1:0] cell_write_wbuffer_addr,
    input wr_en,
    input [DRAM_BUCKET_ADDR_WIDTH-1:0] wr_dram_bucket_addr,
    input [WBUFFER_ADDR_WIDTH-1:0] wr_wbuffer_addr,
    // read request
    input rd_en,
    input [DRAM_BUCKET_ADDR_WIDTH-1:0] rd_dram_bucket_addr,
    input [WBUFFER_ADDR_WIDTH-1:0] rd_wbuffer_addr,
    input [BATCH_PREFETCH_ADDR_WIDTH-1:0] rd_batch_prefetch_addr,
    // data read to tx
    output [CELL_DATA_WIDTH-1:0] rdata_out,
    output [DRAM_READ_META_WIDTH-1:0] read_meta_out,
    output rdata_out_valid,
    input rdata_out_rd,
    // data read from dram
    input [CELL_DATA_WIDTH-1:0] rdata_in,
    input rdata_in_valid,
    output rdata_in_rd,
    // data write to dram
    output [CELL_DATA_WIDTH-1:0] wdata_out,
    output wdata_valid,
    input wdata_rd,
    // request to dram
    output [REQ_WIDTH-1:0] req_out,
    output req_valid,
    input req_rd,
    // sram to dram credit send
    output reg increase_wbuffer_credit,
    // start signal
    output reg running,
    input [RANK_WIDTH-1:0] current_rank,
    output [RANK_WIDTH-1:0] median_rank,
    output reg [RANK_WIDTH-1:0] min_rank
    );

    localparam DRAM_WRITE_REQ_WIDTH = DRAM_BUCKET_ADDR_WIDTH + WBUFFER_ADDR_WIDTH;
    localparam DRAM_READ_REQ_WIDTH = BATCH_PREFETCH_ADDR_WIDTH + DRAM_BUCKET_ADDR_WIDTH + WBUFFER_ADDR_WIDTH;
    localparam WBUFFER_READ_REQ_WIDTH = WBUFFER_ADDR_WIDTH + 1;
    localparam WBUFFER_TOTAL_SIZE = 1 << WBUFFER_ADDR_WIDTH;

    localparam REQ_READ = 0;
    localparam REQ_WRITE = 1;

    // scheduler
    wire [DRAM_WRITE_REQ_WIDTH-1:0] wreq;
    wire wreq_valid;
    wire wreq_rd;

    wire [DRAM_READ_REQ_WIDTH-1:0] rreq;
    wire rreq_rd;
    wire rreq_valid;

    wire [WBUFFER_ADDR_WIDTH-1:0] req_sched_wbuffer_addr;
    wire req_sched_type;
    wire [DRAM_BUCKET_ADDR_WIDTH-1:0] req_sched_dram_bucket_addr;
    wire req_sched_valid;
    wire req_sched_rd;
    wire [BATCH_PREFETCH_ADDR_WIDTH-1:0] req_sched_batch_prefetch_addr;

    // check cache
    wire [DRAM_BUCKET_ADDR_WIDTH-1:0] tag_lhs;
    wire tag_lhs_valid;
    wire [DRAM_BUCKET_ADDR_WIDTH-1:0] tag_rhs;
    wire tag_rhs_valid;
    wire [WBUFFER_ADDR_WIDTH-1:0] req_wbuffer_checked;
    wire wbuffer_hit;
    wire [WBUFFER_ADDR_WIDTH-1:0] wbuffer_tag_read_addr;
    wire wbuffer_tag_read_en;
    wire [DRAM_BUCKET_ADDR_WIDTH-1:0] wbuffer_tag_read;

    reg [WBUFFER_ADDR_WIDTH-1:0] wr_wbuffer_addr_reg;
    reg [DRAM_BUCKET_ADDR_WIDTH-1:0] wr_dram_bucket_addr_reg;
    reg wr_valid_reg;

    reg [15:0] wbuffer_hit_cnt; // debug
    reg [15:0] wr_req_cnt;
    
    // req scheduled out
    reg req_sched_valid_reg;
    reg req_sched_type_reg;
    reg [DRAM_BUCKET_ADDR_WIDTH-1:0] req_sched_dram_bucket_addr_reg;
    reg [WBUFFER_ADDR_WIDTH-1:0] req_sched_wbuffer_addr_reg;
    reg [BATCH_PREFETCH_ADDR_WIDTH-1:0] req_sched_batch_prefetch_addr_reg;
    wire req_checked_rd;

    // req checked wcache
    reg req_checked_valid_reg;
    reg req_checked_type_reg;
    reg [DRAM_BUCKET_ADDR_WIDTH-1:0] req_checked_dram_bucket_addr_reg;
    reg [BATCH_PREFETCH_ADDR_WIDTH-1:0] req_checked_batch_prefetch_addr_reg;
    wire req_splitted_rd;

    // req splited
    wire [$clog2(BATCH_SIZE)-1:0] batch_cnt;
    wire [WBUFFER_ADDR_WIDTH-1:0] req_wbuffer_addr_out;
    wire [DRAM_BUCKET_ADDR_WIDTH-1:0] req_bucket_addr_out;
    wire req_type_out;
    wire [PREFETCH_ADDR_WIDTH-1:0] req_prefetch_addr_out;

    // wcache valid map
    reg [WBUFFER_TOTAL_SIZE-1:0] wbuffer_valid_map;

    // wbuffer read req
    wire [WBUFFER_READ_REQ_WIDTH-1:0] wbuffer_read_req_fifo_wdata;
    wire wbuffer_read_req_fifo_wdata_valid;
    wire [WBUFFER_READ_REQ_WIDTH-1:0] wbuffer_read_req_fifo_rdata;
    wire wbuffer_read_req_fifo_rdata_rd;
    wire wbuffer_read_req_fifo_rdata_valid;

    // wbuffer read port
    wire [CELL_DATA_WIDTH-1:0] wbuffer_read_data;
    wire [WBUFFER_ADDR_WIDTH-1:0] wbuffer_read_addr;
    wire wbuffer_read_en;
    wire wbuffer_read_type;
    wire wbuffer_read_rd;

    reg wbuffer_read_en_reg;
    reg [WBUFFER_ADDR_WIDTH-1:0] wbuffer_read_addr_reg;
    reg wbuffer_read_type_reg;

    reg wbuffer_read_type_r1;
    reg wbuffer_read_type_r2;

    // wbuffer read data
    reg [CELL_DATA_WIDTH-1:0] wbuffer_data_reg;
    reg wbuffer_data_valid_r1;
    reg wbuffer_data_valid_r2;

    // dram read data fifo
    reg read_data_fifo_dram_rdata_rd;
    wire read_data_fifo_dram_rdata_valid;
    wire [CELL_DATA_WIDTH-1:0] read_data_fifo_dram_rdata;
    
    // dram read meta fifo
    wire read_meta_fifo_dram_wdata_valid;
    wire read_meta_fifo_dram_rdata_valid;
    reg read_meta_fifo_dram_rdata_rd;
    wire [DRAM_READ_META_WIDTH-1:0] read_meta_fifo_dram_rdata;

    // wbuffer read data fifo
    wire read_data_fifo_wbuffer_wdata_valid;
    wire read_data_fifo_wbuffer_wdata_rd;
    reg read_data_fifo_wbuffer_rdata_rd;
    wire read_data_fifo_wbuffer_rdata_valid;
    wire [CELL_DATA_WIDTH-1:0] read_data_fifo_wbuffer_rdata;
    
    // wbuffer read meta fifo
    wire read_meta_fifo_wbuffer_wdata_valid;
    wire read_meta_fifo_wbuffer_rdata_valid;
    reg read_meta_fifo_wbuffer_rdata_rd;
    wire [DRAM_READ_META_WIDTH-1:0] read_meta_fifo_wbuffer_rdata;

    // read data out
    wire read_data_dram_valid;
    wire read_data_wbuffer_valid;
    wire read_data_dram_rd;
    wire read_data_wbuffer_rd;

    // start signal
    wire scheduler_running;
    wire wbuffer_running;
    wire dram_cell_arbitrator_running;
    wire split_request_running;
    wire check_cache_running;

    // debug
    assign d_req_sched_valid = req_sched_valid;
    assign d_req_sched_type = req_sched_type;
    assign d_req_sched_rd = req_sched_rd;
    assign d_req_checked_valid = req_sched_valid_reg;
    assign d_req_checked_type = req_sched_type_reg;
    assign d_req_checked_rd = req_checked_rd;
    assign d_req_splitted_valid = req_checked_valid_reg;
    assign d_req_splitted_type = req_checked_type_reg;
    assign d_req_splitted_rd = req_splitted_rd;
    assign d_req_out_valid = req_valid;
    assign d_req_out_type = req_out[0];
    assign d_req_out_rd = req_rd;

    assign d_wbuffer_read_en = wbuffer_read_en;
    assign d_wbuffer_read_rd = wbuffer_read_rd;
    assign d_wbuffer_read_en_reg = wbuffer_read_en_reg;
    assign d_increase_wbuffer_credit = increase_wbuffer_credit;
    assign d_wr_req_cnt = wr_req_cnt;

    assign d_next_wbuffer_addr = next_wbuffer_addr;
    assign d_wbuffer_read_addr = wbuffer_read_addr;
    assign d_wbuffer_hit = wbuffer_hit;
    assign d_tag_lhs = tag_lhs;
    assign d_tag_lhs_valid = tag_lhs_valid;
    assign d_tag_rhs = tag_rhs;
    assign d_tag_rhs_valid = tag_rhs_valid;
    assign d_sched_wbuffer_addr = req_sched_wbuffer_addr_reg;
    
    assign d_wr_wbuffer_addr = wr_wbuffer_addr;
    assign d_alloc_wbuffer = alloc_wbuffer;
    assign d_wbuffer_hit_cnt = wbuffer_hit_cnt;
    assign d_wr_dram_addr = wr_dram_bucket_addr;
    assign d_wbuffer_tag_read_en = wbuffer_tag_read_en;
    assign d_wbuffer_tag_read_addr = wbuffer_tag_read_addr;
    assign d_wr_dram_addr_reg = wr_dram_bucket_addr_reg;
    assign d_wr_wbuffer_addr_reg = wr_wbuffer_addr_reg;
    assign d_wr_valid_reg = wr_valid_reg;
    assign d_wr_en = wr_en;
    assign d_wbuffer_read_data_valid = read_data_wbuffer_valid;
    assign d_wbuffer_read_data_rd = read_data_wbuffer_rd;
    assign d_dram_read_data_valid = read_data_dram_valid;
    assign d_dram_read_data_rd = read_data_dram_rd;

    always @(posedge clk) begin
        if (~rst_n) begin
            wbuffer_hit_cnt <= #TCQ 0;
            wr_req_cnt <= #TCQ 0;
        end
        else begin
            if (wbuffer_read_req_fifo_wdata_valid && req_type_out) begin
                wbuffer_hit_cnt <= #TCQ wbuffer_hit_cnt + 1;
            end

            if (wr_en) begin
                wr_req_cnt <= #TCQ wr_req_cnt + 1;
            end
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            running <= #TCQ 0;
        end
        else begin
            running <= #TCQ wbuffer_running &
                scheduler_running &
                dram_cell_arbitrator_running &
                check_cache_running &
                split_request_running;
        end
    end 

    // credits
    always @(posedge clk) begin
        if (~rst_n) begin
            increase_wbuffer_credit <= #TCQ 0;
        end
        else begin
            increase_wbuffer_credit <= #TCQ wbuffer_read_en;
        end
    end

    wbuffer #(
        .DATA_WIDTH(CELL_DATA_WIDTH),
        .ADDR_WIDTH(WBUFFER_ADDR_WIDTH),
        .TCQ(TCQ)
    ) wbuffer_i (
        .clk(clk),
        .rst_n(rst_n),
        // read port
        .rd_en(wbuffer_read_en),
        .r_addr(wbuffer_read_addr_reg),
        .r_data(wbuffer_read_data),
        // write port
        .wr_en(wdata_valid_in),
        .w_data(wdata_in),
        .w_addr(cell_write_wbuffer_addr),
        // alloc port
        .next_free_addr(next_wbuffer_addr),
        .alloc_en(alloc_wbuffer),
        // free port
        .return_addr(wbuffer_read_addr_reg),
        .free_en(wbuffer_read_en),
        .running(wbuffer_running)
    );

    always @(posedge clk) begin
        if (~rst_n) begin
            wbuffer_read_en_reg <= #TCQ 0;
        end
        else begin
            if (wbuffer_read_rd) begin
                if (wbuffer_read_req_fifo_rdata_valid) begin
                    wbuffer_read_en_reg <= #TCQ 1;
                    wbuffer_read_addr_reg <= #TCQ wbuffer_read_addr;
                    wbuffer_read_type_reg <= #TCQ wbuffer_read_type;
                end
                else begin
                    wbuffer_read_en_reg <= #TCQ 0;
                end
            end
        end
    end

    // wbuffer read
    assign {wbuffer_read_addr, wbuffer_read_type} = wbuffer_read_req_fifo_rdata;
    assign wbuffer_read_req_fifo_rdata_rd = wbuffer_read_rd;

    assign wbuffer_read_rd = (wdata_valid) ? wdata_rd : ((read_data_fifo_wbuffer_wdata_valid) ? read_data_fifo_wbuffer_wdata_rd : 1'b1);
    assign wbuffer_read_en = wbuffer_read_en_reg & wbuffer_read_rd;

    assign wdata_valid = wbuffer_data_valid_r2 && wbuffer_read_type_r2;
    assign read_data_fifo_wbuffer_wdata_valid = wbuffer_data_valid_r2 && (~wbuffer_read_type_r2);
    assign wdata_out = wbuffer_data_reg;

    always @(posedge clk) begin
        if (wbuffer_read_rd) begin
            wbuffer_data_reg <= #TCQ wbuffer_read_data;
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            wbuffer_data_valid_r1 <= #TCQ 0;
            wbuffer_data_valid_r2 <= #TCQ 0;
        end
        else begin
            if (wbuffer_read_rd) begin
                if (wbuffer_read_en) begin
                    wbuffer_data_valid_r1 <= #TCQ 1;
                    wbuffer_read_type_r1 <= #TCQ wbuffer_read_type_reg;
                end
                else begin
                    wbuffer_data_valid_r1 <= #TCQ 0;
                end

                if (wbuffer_data_valid_r1) begin
                    wbuffer_data_valid_r2 <= #TCQ 1;
                    wbuffer_read_type_r2 <= #TCQ wbuffer_read_type_r1;
                end
                else begin
                    wbuffer_data_valid_r2 <= #TCQ 0;
                end
            end
        end
    end

    wire [RANK_WIDTH-1:0] min_rank_candidate;

    fwft_pifo #(
        .DATA_WIDTH(DRAM_WRITE_REQ_WIDTH),
        .DEPTH(WBUFFER_TOTAL_SIZE),
        .BATCH(BATCH_SIZE),
        .RANK_WIDTH(RANK_WIDTH)
    ) fwft_fifo_dram_write_req_i (
        .clk(clk),
        .rst_n(rst_n),
        .wdata_valid(wr_en),
        .wdata({wr_dram_bucket_addr, wr_wbuffer_addr}),
        .wrank(current_rank),
        .rdata_rd(wreq_rd),
        .rrank(min_rank_candidate),
        .rdata(wreq),
        .rdata_valid(wreq_valid),
        .current_rank_median(median_rank)
    );

    always @(posedge clk) begin
        if (~rst_n) begin
            min_rank <= 0;
        end
        else begin
            if (wreq_rd && wreq_valid) min_rank <= min_rank_candidate;
        end
    end

    fwft_fifo #(
        .DATA_WIDTH(DRAM_READ_REQ_WIDTH),
        .DEPTH(DRAM_READ_REQ_FIFO_DEPTH / BATCH_SIZE),
        .TCQ(TCQ)
    ) fwft_fifo_dram_read_req_i (
        .clk(clk),
        .rst_n(rst_n),
        .wdata_valid(rd_en),
        .wdata({rd_batch_prefetch_addr, rd_dram_bucket_addr, rd_wbuffer_addr}),
        .wdata_rd(),
        .rdata_rd(rreq_rd),
        .rdata(rreq),
        .rdata_valid(rreq_valid),
        .current_depth(d_dram_read_queue_len)
    );

    read_first_scheduler #(
        .WBUFFER_ADDR_WIDTH(WBUFFER_ADDR_WIDTH),
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .BATCH_PREFETCH_ADDR_WIDTH(BATCH_PREFETCH_ADDR_WIDTH),
        .BATCH_SIZE(1), // do not need batch
        .TCQ(TCQ)
    ) read_first_scheduler_i (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // read req
        .read_req_in(rreq),
        .read_req_valid(rreq_valid),
        .read_req_rd(rreq_rd),
        // write req
        .write_req_in(wreq),
        .write_req_valid(wreq_valid),
        .write_req_rd(wreq_rd),
        // req out
        .wbuffer_addr(req_sched_wbuffer_addr),
        .bucket_addr(req_sched_dram_bucket_addr),
        .batch_prefetch_addr(req_sched_batch_prefetch_addr),
        .req_valid(req_sched_valid),
        .req_type(req_sched_type),
        .req_out_rd(req_sched_rd),
        // start signal
        .running(scheduler_running)
    );

    // wbuffer tag map
    wbuffer_tag #(
        .TAG_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .ADDR_WIDTH(WBUFFER_ADDR_WIDTH),
        .TCQ(TCQ)
    ) wbuffer_tag_i (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // write tag
        .tag_in(wr_dram_bucket_addr),
        .wr_tag_addr(wr_wbuffer_addr),
        .wr_tag_en(wr_en),
        // read tag
        .rd_tag_addr(wbuffer_tag_read_addr),
        .tag_out(wbuffer_tag_read),
        .rd_tag_en(wbuffer_tag_read_en)
    );

    assign wbuffer_tag_read_en = (req_sched_rd) ? req_sched_valid : req_sched_valid_reg;
    assign wbuffer_tag_read_addr = (req_sched_rd) ? req_sched_wbuffer_addr : req_sched_wbuffer_addr_reg;
    assign tag_lhs = ((wr_wbuffer_addr_reg == req_sched_wbuffer_addr_reg) && wr_valid_reg) ? wr_dram_bucket_addr_reg : wbuffer_tag_read;

    // wbuffer valid map
    always @(posedge clk) begin
        if (~rst_n) begin
            wbuffer_valid_map <= #TCQ 0;
            wr_valid_reg <= #TCQ 0;
        end
        else begin
            if (wr_en) begin
                wbuffer_valid_map[wr_wbuffer_addr] <= #TCQ 1;
                wr_valid_reg <= #TCQ 1;
                wr_dram_bucket_addr_reg <= #TCQ wr_dram_bucket_addr;
                wr_wbuffer_addr_reg <= #TCQ wr_wbuffer_addr;
            end
            else begin
                wr_valid_reg <= #TCQ 0;
            end

            if (wbuffer_hit) begin
                wbuffer_valid_map[req_wbuffer_checked] <= #TCQ 0;
            end
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            req_sched_valid_reg <= #TCQ 0;
        end
        else begin
            if (req_sched_rd) begin
                if (req_sched_valid) begin
                    req_sched_valid_reg <= #TCQ 1;
                    req_sched_wbuffer_addr_reg <= #TCQ req_sched_wbuffer_addr;
                    req_sched_dram_bucket_addr_reg <= #TCQ req_sched_dram_bucket_addr;
                    req_sched_type_reg <= #TCQ req_sched_type;
                    req_sched_batch_prefetch_addr_reg <= #TCQ req_sched_batch_prefetch_addr;
                end
                else begin
                    req_sched_valid_reg <= #TCQ 0;
                end
            end
        end
    end

    assign req_sched_rd = (~req_sched_valid_reg) || req_checked_rd;

    always @(posedge clk) begin
        if (~rst_n) begin
            req_checked_valid_reg <= #TCQ 0;
        end
        else begin
            if (req_checked_rd) begin
                if (req_sched_valid_reg) begin
                    req_checked_valid_reg <= #TCQ 1;
                    req_checked_dram_bucket_addr_reg <= #TCQ req_sched_dram_bucket_addr_reg;
                    req_checked_type_reg <= #TCQ req_sched_type_reg;
                    req_checked_batch_prefetch_addr_reg <= #TCQ req_sched_batch_prefetch_addr_reg;
                end
                else begin
                    req_checked_valid_reg <= #TCQ 0;
                end
            end
        end
    end

    assign req_checked_rd = (~req_checked_valid_reg) || req_splitted_rd;

    assign tag_lhs_valid = (wbuffer_hit && (req_wbuffer_checked == req_sched_wbuffer_addr_reg)) ? 0 : wbuffer_valid_map[req_sched_wbuffer_addr_reg];
    assign tag_rhs = req_sched_dram_bucket_addr_reg;
    assign tag_rhs_valid = req_sched_valid_reg;

    wire cache_hit;

    check_cache #(
        .TAG_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .CACHE_ADDR_WIDTH(WBUFFER_ADDR_WIDTH),
        .TCQ(TCQ)
    ) check_cache_i (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // left hand tag
        .tag_lhs_in(tag_lhs),
        .tag_lhs_valid_in(tag_lhs_valid),
        // right hand tag
        .tag_rhs_in(tag_rhs),
        .tag_rhs_valid_in(tag_rhs_valid),
        .cache_addr_in(req_sched_wbuffer_addr_reg),
        // check cache status
        .cache_addr_out(req_wbuffer_checked),
        .cache_hit(cache_hit),
        .check_rd(req_splitted_rd),
        // start signal
        .running(check_cache_running)
    );

    assign wbuffer_hit = cache_hit;

    split_request #(
        .BATCH_SIZE(BATCH_SIZE),
        .HBM_ADDR_WIDTH_PER_AXI_PORT(HBM_ADDR_WIDTH_PER_AXI_PORT),
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .WBUFFER_ADDR_WIDTH(WBUFFER_ADDR_WIDTH),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .BATCH_PREFETCH_ADDR_WIDTH(BATCH_PREFETCH_ADDR_WIDTH),
        .TCQ(TCQ)
    ) split_request_i (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // req in
        .wbuffer_hit(wbuffer_hit),
        .req_valid_in(req_checked_valid_reg),
        .req_rd_in(req_splitted_rd),
        .req_bucket_addr_in(req_checked_dram_bucket_addr_reg),
        .req_wbuffer_addr_in(req_wbuffer_checked),
        .req_type_in(req_checked_type_reg),
        .req_batch_prefetch_addr(req_checked_batch_prefetch_addr_reg),
        // req out
        .req_valid_out(req_valid),
        .wbuffer_read_en(wbuffer_read_req_fifo_wdata_valid),
        .read_meta_dram_valid(read_meta_fifo_dram_wdata_valid),
        .read_meta_wbuffer_valid(read_meta_fifo_wbuffer_wdata_valid),
        .req_type_out(req_type_out),
        .req_prefetch_addr_out(req_prefetch_addr_out),
        .req_rd_out(req_rd),
        .req_wbuffer_addr_out(req_wbuffer_addr_out),
        .req_bucket_addr_out(req_bucket_addr_out),
        .cnt(batch_cnt),
        .req_out(req_out),
        // start signal
        .running(split_request_running)
    );

    // wbuffer read req enqueue
    assign wbuffer_read_req_fifo_wdata = {req_wbuffer_addr_out, req_type_out};

    fwft_fifo #(
        .DATA_WIDTH(WBUFFER_READ_REQ_WIDTH),
        .DEPTH(WBUFFER_TOTAL_SIZE),
        .TCQ(TCQ)
    ) fwft_fifo_wbuffer_read_req_i (
        .clk(clk),
        .rst_n(rst_n),
        .wdata_valid(wbuffer_read_req_fifo_wdata_valid),
        .wdata(wbuffer_read_req_fifo_wdata),
        .wdata_rd(),
        .rdata_rd(wbuffer_read_req_fifo_rdata_rd),
        .rdata(wbuffer_read_req_fifo_rdata),
        .rdata_valid(wbuffer_read_req_fifo_rdata_valid),
        .current_depth(d_wbuffer_read_queue_len)
    );

    fwft_fifo #(
        .DATA_WIDTH(CELL_DATA_WIDTH),
        .DEPTH(WBUFFER_TOTAL_SIZE),
        .TCQ(TCQ)
    ) dram_read_data_fifo_i (
        .clk(clk),
        .rst_n(rst_n),
        .wdata_valid(rdata_in_valid),
        .wdata(rdata_in),
        .wdata_rd(rdata_in_rd),
        .rdata_rd(read_data_fifo_dram_rdata_rd),
        .rdata(read_data_fifo_dram_rdata),
        .rdata_valid(read_data_fifo_dram_rdata_valid),
        .current_depth(d_dram_read_data_queue_len)
    );

    fwft_fifo #(
        .DATA_WIDTH(DRAM_READ_META_WIDTH),
        .DEPTH(DRAM_READ_REQ_FIFO_DEPTH),
        .TCQ(TCQ)
    ) dram_read_meta_fifo_i (
        .clk(clk),
        .rst_n(rst_n),
        .wdata_valid(read_meta_fifo_dram_wdata_valid),
        .wdata({req_prefetch_addr_out, req_bucket_addr_out, batch_cnt}),
        .wdata_rd(),
        .rdata_rd(read_meta_fifo_dram_rdata_rd),
        .rdata(read_meta_fifo_dram_rdata),
        .rdata_valid(read_meta_fifo_dram_rdata_valid),
        .current_depth(d_dram_read_meta_queue_len)
    );

    fwft_fifo #(
        .DATA_WIDTH(CELL_DATA_WIDTH),
        .DEPTH(WBUFFER_TOTAL_SIZE),
        .TCQ(TCQ)
    ) wbuffer_read_data_fifo_i (
        .clk(clk),
        .rst_n(rst_n),
        .wdata_valid(read_data_fifo_wbuffer_wdata_valid),
        .wdata(wbuffer_data_reg),
        .wdata_rd(read_data_fifo_wbuffer_wdata_rd),
        .rdata_rd(read_data_fifo_wbuffer_rdata_rd),
        .rdata(read_data_fifo_wbuffer_rdata),
        .rdata_valid(read_data_fifo_wbuffer_rdata_valid),
        .current_depth(d_wbuffer_read_data_queue_len)
    );

    fwft_fifo #(
        .DATA_WIDTH(DRAM_READ_META_WIDTH),
        .DEPTH(DRAM_READ_REQ_FIFO_DEPTH),
        .TCQ(TCQ)
    ) wbuffer_read_meta_fifo_i (
        .clk(clk),
        .rst_n(rst_n),
        .wdata_valid(read_meta_fifo_wbuffer_wdata_valid),
        .wdata({req_prefetch_addr_out, req_bucket_addr_out, batch_cnt}),
        .wdata_rd(),
        .rdata_rd(read_meta_fifo_wbuffer_rdata_rd),
        .rdata(read_meta_fifo_wbuffer_rdata),
        .rdata_valid(read_meta_fifo_wbuffer_rdata_valid),
        .current_depth(d_wbuffer_read_meta_queue_len)
    );

    // read meta data enqueue
    // assign read_meta_fifo_dram_wdata_valid = req_checked_valid_reg & (~req_checked_type_reg) & ~wbuffer_hit & req_rd;
    // assign read_meta_fifo_wbuffer_wdata_valid = req_checked_valid_reg & (~req_checked_type_reg) & wbuffer_hit;

    assign read_data_wbuffer_valid = read_meta_fifo_wbuffer_rdata_valid & read_data_fifo_wbuffer_rdata_valid;
    assign read_data_dram_valid = read_meta_fifo_dram_rdata_valid & read_data_fifo_dram_rdata_valid;

    assign read_meta_fifo_wbuffer_rdata_rd = read_data_wbuffer_valid & read_data_wbuffer_rd;
    assign read_data_fifo_wbuffer_rdata_rd = read_data_wbuffer_valid & read_data_wbuffer_rd;
    assign read_meta_fifo_dram_rdata_rd = read_data_dram_valid & read_data_dram_rd;
    assign read_data_fifo_dram_rdata_rd = read_data_dram_valid & read_data_dram_rd;

    dram_cell_arbitrator #(
        .DATA_WIDTH(CELL_DATA_WIDTH),
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .BATCH_SIZE(BATCH_SIZE),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .TCQ(TCQ)
    ) dram_cell_arbitrator_i (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // port 1
        .rdata_in_0(read_data_fifo_wbuffer_rdata),
        .read_meta_in_0(read_meta_fifo_wbuffer_rdata),
        .rdata_valid_in_0(read_data_wbuffer_valid),
        .rdata_rd_in_0(read_data_wbuffer_rd),
        // port 2
        .rdata_in_1(read_data_fifo_dram_rdata),
        .read_meta_in_1(read_meta_fifo_dram_rdata),
        .rdata_valid_in_1(read_data_dram_valid),
        .rdata_rd_in_1(read_data_dram_rd),
        // output
        .rdata_out(rdata_out),
        .read_meta_out(read_meta_out),
        .rdata_valid_out(rdata_out_valid),
        .rdata_rd_out(rdata_out_rd),
        // start signal
        .running(dram_cell_arbitrator_running)
    );

endmodule
