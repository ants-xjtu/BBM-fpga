`timescale 1ns / 1ps

module read_first_scheduler_tb (

    );

    parameter WBUFFER_ADDR_WIDTH = 4;
    parameter DRAM_BUCKET_ADDR_WIDTH = 4;
    parameter PREFETCH_ADDR_WIDTH = 8;
    parameter BATCH_SIZE = 1;
    parameter CELL_NUM_WIDTH = 5;

    localparam READ_REQ_WIDTH = DRAM_BUCKET_ADDR_WIDTH + WBUFFER_ADDR_WIDTH;
    localparam WRITE_REQ_WIDTH = DRAM_BUCKET_ADDR_WIDTH + WBUFFER_ADDR_WIDTH;
    localparam WBUFFER_SIZE = 1 << WBUFFER_ADDR_WIDTH;
    localparam READ_REQ_NUM = 16;
    localparam WRITE_REQ_NUM = 16;
    localparam READ = 1'b0;
    localparam WRITE = 1'b1;
    localparam PRBS_WIDTH = 23;
    localparam TCQ = 1;

    // clock and reset
    reg clk;
    reg rst_n;

    // read req
    wire [READ_REQ_WIDTH-1:0] read_req_in;
    reg read_req_valid;
    wire read_req_rd;

    // write req
    wire [WRITE_REQ_WIDTH-1:0] write_req_in;
    reg write_req_valid;
    wire write_req_rd;

    // req out
    wire [WBUFFER_ADDR_WIDTH-1:0] wbuffer_addr;
    wire [DRAM_BUCKET_ADDR_WIDTH-1:0] bucket_addr;
    wire req_valid;
    wire req_type;
    reg req_out_rd;

    // start signal
    wire running;

    // read request payload
    reg [WBUFFER_ADDR_WIDTH-1:0] read_req_wbuffer_addr;
    reg [DRAM_BUCKET_ADDR_WIDTH-1:0] read_req_dram_bucket;

    // write request payload
    reg [WBUFFER_ADDR_WIDTH-1:0] write_req_wbuffer_addr;
    reg [DRAM_BUCKET_ADDR_WIDTH-1:0] write_req_dram_bucket;

    // gap PRBS for read source
    reg [PRBS_WIDTH-1:0] read_gap_prbs_seed;
    reg read_gap_prbs_load_seed;
    reg read_gap_prbs_en;
    wire [PRBS_WIDTH-1:0] read_gap_prbs_out;

    // gap PRBS for write source
    reg [PRBS_WIDTH-1:0] write_gap_prbs_seed;
    reg write_gap_prbs_load_seed;
    reg write_gap_prbs_en;
    wire [PRBS_WIDTH-1:0] write_gap_prbs_out;

    reg [PRBS_WIDTH-1:0] req_out_prbs_seed;
    reg req_out_prbs_load_seed;
    reg req_out_prbs_en;
    wire [PRBS_WIDTH-1:0] req_out_prbs_out;

    reg [2:0] read_gap_cnt;
    reg [2:0] write_gap_cnt;
    wire [2:0] read_gap_cycles;
    wire [2:0] write_gap_cycles;
    reg [2:0] req_out_stall_cnt;
    wire [2:0] req_out_stall_cycles;
    integer read_req_sent;
    integer write_req_sent;
    integer read_req_recv;
    integer write_req_recv;

    assign read_req_in = {read_req_dram_bucket, read_req_wbuffer_addr};
    assign write_req_in = {write_req_dram_bucket, write_req_wbuffer_addr};
    assign read_gap_cycles = read_gap_prbs_out[2:0];
    assign write_gap_cycles = write_gap_prbs_out[2:0];
    assign req_out_stall_cycles = (req_out_prbs_out[2:0] < 3'd5) ? req_out_prbs_out[2:0] : (req_out_prbs_out[2:0] - 3'd5);

    read_first_scheduler #(
        .WBUFFER_ADDR_WIDTH(WBUFFER_ADDR_WIDTH),
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .BATCH_SIZE(BATCH_SIZE),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH)
    ) UUT (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // read req
        .read_req_in(read_req_in),
        .read_req_valid(read_req_valid),
        .read_req_rd(read_req_rd),
        // write req
        .write_req_in(write_req_in),
        .write_req_valid(write_req_valid),
        .write_req_rd(write_req_rd),
        // req out
        .wbuffer_addr(wbuffer_addr),
        .bucket_addr(bucket_addr),
        .req_valid(req_valid),
        .req_type(req_type),
        .req_out_rd(req_out_rd),
        // start signal
        .running(running)
    );

    prbs #(
        .PRBS_WIDTH(PRBS_WIDTH),
        .SEED(23'h123456)
    ) read_gap_prbs_i (
        .clk(clk),
        .rst_n(rst_n),
        .prbs_seed(read_gap_prbs_seed),
        .prbs_load_seed(read_gap_prbs_load_seed),
        .prbs_en(read_gap_prbs_en),
        .prbs_out(read_gap_prbs_out)
    );

    prbs #(
        .PRBS_WIDTH(PRBS_WIDTH),
        .SEED(23'h654321)
    ) write_gap_prbs_i (
        .clk(clk),
        .rst_n(rst_n),
        .prbs_seed(write_gap_prbs_seed),
        .prbs_load_seed(write_gap_prbs_load_seed),
        .prbs_en(write_gap_prbs_en),
        .prbs_out(write_gap_prbs_out)
    );

    prbs #(
        .PRBS_WIDTH(PRBS_WIDTH),
        .SEED(23'h345678)
    ) req_out_prbs_i (
        .clk(clk),
        .rst_n(rst_n),
        .prbs_seed(req_out_prbs_seed),
        .prbs_load_seed(req_out_prbs_load_seed),
        .prbs_en(req_out_prbs_en),
        .prbs_out(req_out_prbs_out)
    );

    initial begin
        clk = 1'b1;
        forever #5 clk = ~clk;
    end

    initial begin
        $dumpfile("read_first_scheduler_tb.vcd");
        $dumpvars(0, read_first_scheduler_tb);
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            read_req_valid <= #TCQ 1'b0;
            read_req_dram_bucket <= #TCQ {DRAM_BUCKET_ADDR_WIDTH{1'b0}};
            read_req_wbuffer_addr <= #TCQ {WBUFFER_ADDR_WIDTH{1'b0}};
            read_gap_cnt <= #TCQ 3'd0;
            read_req_sent <= #TCQ 0;
        end
        else if (running && (read_req_sent < READ_REQ_NUM)) begin
            if (read_req_valid) begin
                if (read_req_rd) begin
                    read_req_sent <= #TCQ read_req_sent + 1;
                    
                    if (read_req_sent < READ_REQ_NUM - 1) begin
                        read_req_dram_bucket <= #TCQ read_req_dram_bucket + 1'b1;
                        read_req_wbuffer_addr <= #TCQ read_req_wbuffer_addr + 1'b1;
                        if (read_gap_cycles == 3'd0) begin
                            read_req_valid <= #TCQ 1'b1;
                            read_gap_cnt <= #TCQ 3'd0;
                        end
                        else begin
                            read_req_valid <= #TCQ 1'b0;
                            read_gap_cnt <= #TCQ read_gap_cycles;
                        end
                    end
                    else begin
                        read_req_valid <= #TCQ 1'b0;
                    end
                end
            end
            else if (read_gap_cnt > 3'd1) begin
                read_gap_cnt <= #TCQ read_gap_cnt - 1'b1;
            end
            else begin
                read_gap_cnt <= #TCQ 3'd0;
                read_req_valid <= #TCQ 1'b1;
            end
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            write_req_valid <= #TCQ 1'b0;
            write_req_dram_bucket <= #TCQ {DRAM_BUCKET_ADDR_WIDTH{1'b0}};
            write_req_wbuffer_addr <= #TCQ WBUFFER_SIZE - 1;
            write_gap_cnt <= #TCQ 3'd0;
            write_req_sent <= #TCQ 0;
        end
        else if (running && (write_req_sent < WRITE_REQ_NUM)) begin
            if (write_req_valid) begin
                if (write_req_rd) begin
                    write_req_sent <= #TCQ write_req_sent + 1;
                                        
                    if (write_req_sent < WRITE_REQ_NUM - 1) begin
                        write_req_dram_bucket <= #TCQ write_req_dram_bucket + 1'b1;
                        write_req_wbuffer_addr <= #TCQ write_req_wbuffer_addr - 1'b1;
                        if (write_gap_cycles == 3'd0) begin
                            write_req_valid <= #TCQ 1'b1;
                            write_gap_cnt <= #TCQ 3'd0;
                        end
                        else begin
                            write_req_valid <= #TCQ 1'b0;
                            write_gap_cnt <= #TCQ write_gap_cycles;
                        end
                    end
                    else begin
                        write_req_valid <= #TCQ 1'b0;
                    end
                end
            end
            else if (write_gap_cnt > 3'd1) begin
                write_gap_cnt <= #TCQ write_gap_cnt - 1'b1;
            end
            else begin
                write_gap_cnt <= #TCQ 3'd0;
                write_req_valid <= #TCQ 1'b1;
            end
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            read_req_recv <= #TCQ 0;
            write_req_recv <= #TCQ 0;
        end
        else if (req_valid && req_out_rd) begin
            if (req_type == READ) begin
                read_req_recv <= #TCQ read_req_recv + 1;
            end
            else begin
                write_req_recv <= #TCQ write_req_recv + 1;
            end
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            req_out_rd <= #TCQ 1'b0;
            req_out_stall_cnt <= #TCQ 3'd0;
        end
        else if (~req_out_rd) begin
            if (req_out_stall_cnt > 3'd1) begin
                req_out_rd <= #TCQ 1'b0;
                req_out_stall_cnt <= #TCQ req_out_stall_cnt - 1'b1;
            end
            else begin
                req_out_rd <= #TCQ 1'b1;
                req_out_stall_cnt <= #TCQ 3'd0;
            end
        end
        else if (req_valid && req_out_rd) begin
            if (req_out_stall_cycles != 3'd0) begin
                req_out_rd <= #TCQ 1'b0;
                req_out_stall_cnt <= #TCQ req_out_stall_cycles;
            end
        end
    end

    initial begin : tb_main
        rst_n = 1'b0;
        read_req_valid = 1'b0;
        write_req_valid = 1'b0;
        req_out_rd = 1'b0;

        read_req_wbuffer_addr = {WBUFFER_ADDR_WIDTH{1'b0}};
        read_req_dram_bucket = {DRAM_BUCKET_ADDR_WIDTH{1'b0}};
        write_req_wbuffer_addr = WBUFFER_SIZE - 1;
        write_req_dram_bucket = {DRAM_BUCKET_ADDR_WIDTH{1'b0}};

        read_gap_prbs_seed = 23'h13579b;
        read_gap_prbs_load_seed = 1'b0;
        read_gap_prbs_en = 1'b0;
        write_gap_prbs_seed = 23'h2468ac;
        write_gap_prbs_load_seed = 1'b0;
        write_gap_prbs_en = 1'b0;
        req_out_prbs_seed = 23'h1bcdef;
        req_out_prbs_load_seed = 1'b0;
        req_out_prbs_en = 1'b0;
        read_req_sent = 0;
        write_req_sent = 0;
        read_req_recv = 0;
        write_req_recv = 0;
        read_gap_cnt = 3'd0;
        write_gap_cnt = 3'd0;
        req_out_stall_cnt = 3'd0;

        #11;
        rst_n = 1'b1;
        req_out_rd = 1'b1;
        read_gap_prbs_load_seed = 1'b1;
        write_gap_prbs_load_seed = 1'b1;
        req_out_prbs_load_seed = 1'b1;

        #10;
        read_gap_prbs_load_seed = 1'b0;
        write_gap_prbs_load_seed = 1'b0;
        read_gap_prbs_en = 1'b1;
        write_gap_prbs_en = 1'b1;
        req_out_prbs_load_seed = 1'b0;
        req_out_prbs_en = 1'b1;

        #1000;
        $finish;
    end

endmodule
