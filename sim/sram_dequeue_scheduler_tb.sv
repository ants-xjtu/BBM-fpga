`timescale 1ns / 1ps

module sram_dequeue_scheduler_tb (

);

    parameter PORT_WIDTH = 3;
    parameter CELL_NUM_WIDTH = 5;
    parameter SRAM_ADDR_WIDTH = 8;
    parameter PREFETCH_ADDR_WIDTH = 8;
    parameter PD_CELL_NUM = 4;
    parameter PACKED_CELL_NUM = 4;
    parameter READ_DATA_FIFO_DEPTH = 8;
    parameter WBUFFER_CREDITS = 8;

    localparam REQ_NUM = 16;
    localparam GROUP_SIZE = 4;
    localparam PRBS_WIDTH = 23;
    localparam TCQ = 1;

    // clock and reset
    reg clk;
    reg rst_n;

    // sram to tx dequeue
    reg sram_read_to_tx_in;
    reg [PORT_WIDTH-1:0] sram_dequeue_tx_port;
    reg [SRAM_ADDR_WIDTH-1:0] sram_dequeue_tx_start_buffer;
    reg [PREFETCH_ADDR_WIDTH-1:0] sram_dequeue_tx_prefetch_buffer;
    reg sram_read_to_tx_first;
    reg sram_dequeue_tx;
    wire sram_read_to_tx_rd;

    // sram to dram dequeue
    reg sram_read_to_dram_in;
    reg [PORT_WIDTH-1:0] sram_dequeue_dram_port;
    reg [SRAM_ADDR_WIDTH-1:0] sram_dequeue_dram_start_buffer;
    reg sram_read_to_dram_first;
    reg sram_dequeue_dram;
    wire sram_read_to_dram_rd;

    // sram read req out
    wire sram_dequeue;
    wire [PORT_WIDTH-1:0] sram_dequeue_port_out;
    wire [PREFETCH_ADDR_WIDTH-1:0] sram_dequeue_prefetch_buffer_out;
    wire sram_read_to_dram_out;
    wire sram_read_to_tx_out;
    wire [SRAM_ADDR_WIDTH-1:0] sram_read_addr;
    wire sram_read_first;
    reg sram_read_rd;

    // credit
    reg increase_wbuffer_credit;
    reg increase_cell_tx_fifo_credit;

    // start signal
    wire running;

    // debug
    wire [$clog2(WBUFFER_CREDITS):0] d_wbuffer_balance;
    wire [CELL_NUM_WIDTH-1:0] d_wbuffer_credit_req;
    wire [$clog2(READ_DATA_FIFO_DEPTH):0] d_cell_tx_fifo_balance;
    wire [CELL_NUM_WIDTH-1:0] d_cell_tx_credit_req;
    wire d_decrease_wbuffer_credit;
    wire d_decrease_cell_tx_credit;
    wire [$clog2(WBUFFER_CREDITS):0] wbuffer_usage;

    // prbs for request group gaps
    reg [PRBS_WIDTH-1:0] tx_gap_prbs_seed;
    reg tx_gap_prbs_load_seed;
    reg tx_gap_prbs_en;
    wire [PRBS_WIDTH-1:0] tx_gap_prbs_out;

    reg [PRBS_WIDTH-1:0] dram_gap_prbs_seed;
    reg dram_gap_prbs_load_seed;
    reg dram_gap_prbs_en;
    wire [PRBS_WIDTH-1:0] dram_gap_prbs_out;

    // prbs for output backpressure
    reg [PRBS_WIDTH-1:0] read_rd_prbs_seed;
    reg read_rd_prbs_load_seed;
    reg read_rd_prbs_en;
    wire [PRBS_WIDTH-1:0] read_rd_prbs_out;

    reg [2:0] tx_gap_cnt;
    reg [2:0] dram_gap_cnt;
    reg [2:0] sram_read_stall_cnt;
    wire [2:0] tx_gap_cycles;
    wire [2:0] dram_gap_cycles;
    wire [2:0] sram_read_stall_cycles;

    integer tx_req_sent;
    integer dram_req_sent;
    integer tx_req_recv;
    integer dram_req_recv;

    reg [7:0] wbuffer_credit_cycle;
    reg [7:0] cell_credit_cycle;

    wire sram_read_valid;

    function [PORT_WIDTH-1:0] tx_port_for;
        input integer idx;
        integer group_idx;
        integer offset;
        integer value;
        begin
            group_idx = idx / GROUP_SIZE;
            offset = idx % GROUP_SIZE;
            value = (group_idx * 3 + offset + 1) % (1 << PORT_WIDTH);
            tx_port_for = value[PORT_WIDTH-1:0];
        end
    endfunction

    function [SRAM_ADDR_WIDTH-1:0] tx_start_buffer_for;
        input integer idx;
        integer group_idx;
        integer offset;
        integer value;
        begin
            group_idx = idx / GROUP_SIZE;
            offset = idx % GROUP_SIZE;
            value = 8'h08 + group_idx * 8 + offset * 3 + group_idx;
            tx_start_buffer_for = value[SRAM_ADDR_WIDTH-1:0];
        end
    endfunction

    function [PREFETCH_ADDR_WIDTH-1:0] tx_prefetch_buffer_for;
        input integer idx;
        integer group_idx;
        integer offset;
        integer value;
        begin
            group_idx = idx / GROUP_SIZE;
            offset = idx % GROUP_SIZE;
            value = 8'h20 + group_idx * 11 + offset * 2;
            tx_prefetch_buffer_for = value[PREFETCH_ADDR_WIDTH-1:0];
        end
    endfunction

    function [PORT_WIDTH-1:0] dram_port_for;
        input integer idx;
        integer group_idx;
        integer offset;
        integer value;
        begin
            group_idx = idx / GROUP_SIZE;
            offset = idx % GROUP_SIZE;
            value = (group_idx * 5 + offset + 2) % (1 << PORT_WIDTH);
            dram_port_for = value[PORT_WIDTH-1:0];
        end
    endfunction

    function [SRAM_ADDR_WIDTH-1:0] dram_start_buffer_for;
        input integer idx;
        integer group_idx;
        integer offset;
        integer value;
        begin
            group_idx = idx / GROUP_SIZE;
            offset = idx % GROUP_SIZE;
            value = 8'h50 + group_idx * 13 + offset * 4 + 1;
            dram_start_buffer_for = value[SRAM_ADDR_WIDTH-1:0];
        end
    endfunction

    assign tx_gap_cycles = tx_gap_prbs_out[2:0];
    assign dram_gap_cycles = dram_gap_prbs_out[2:0];
    assign sram_read_stall_cycles = read_rd_prbs_out[2:0] % 5;
    assign sram_read_valid = sram_read_to_tx_out | sram_read_to_dram_out;

    sram_dequeue_scheduler #(
        .PORT_WIDTH(PORT_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .SRAM_ADDR_WIDTH(SRAM_ADDR_WIDTH),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .PD_CELL_NUM(PD_CELL_NUM),
        .PACKED_CELL_NUM(PACKED_CELL_NUM),
        .READ_DATA_FIFO_DEPTH(READ_DATA_FIFO_DEPTH),
        .WBUFFER_CREDITS(WBUFFER_CREDITS),
        .TCQ(TCQ)
    ) UUT (
        // debug
        .d_wbuffer_balance(d_wbuffer_balance),
        .d_wbuffer_credit_req(d_wbuffer_credit_req),
        .d_cell_tx_fifo_balance(d_cell_tx_fifo_balance),
        .d_cell_tx_credit_req(d_cell_tx_credit_req),
        .d_decrease_wbuffer_credit(d_decrease_wbuffer_credit),
        .d_decrease_cell_tx_credit(d_decrease_cell_tx_credit),
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // sram to tx dequeue
        .sram_read_to_tx_in(sram_read_to_tx_in),
        .sram_dequeue_tx_port(sram_dequeue_tx_port),
        .sram_dequeue_tx_start_buffer(sram_dequeue_tx_start_buffer),
        .sram_dequeue_tx_prefetch_buffer(sram_dequeue_tx_prefetch_buffer),
        .sram_read_to_tx_first(sram_read_to_tx_first),
        .sram_dequeue_tx(sram_dequeue_tx),
        .sram_read_to_tx_rd(sram_read_to_tx_rd),
        // sram to dram dequeue
        .sram_read_to_dram_in(sram_read_to_dram_in),
        .sram_dequeue_dram_port(sram_dequeue_dram_port),
        .sram_dequeue_dram_start_buffer(sram_dequeue_dram_start_buffer),
        .sram_read_to_dram_first(sram_read_to_dram_first),
        .sram_dequeue_dram(sram_dequeue_dram),
        .sram_read_to_dram_rd(sram_read_to_dram_rd),
        // sram read req out
        .sram_dequeue(sram_dequeue),
        .sram_dequeue_port_out(sram_dequeue_port_out),
        .sram_dequeue_prefetch_buffer_out(sram_dequeue_prefetch_buffer_out),
        .sram_read_to_dram_out(sram_read_to_dram_out),
        .sram_read_to_tx_out(sram_read_to_tx_out),
        .sram_read_addr(sram_read_addr),
        .sram_read_first(sram_read_first),
        .sram_read_rd(sram_read_rd),
        // credit
        .increase_cell_tx_fifo_credit(increase_cell_tx_fifo_credit),
        .increase_wbuffer_credit(increase_wbuffer_credit),
        // stat
        .wbuffer_usage(wbuffer_usage),
        // start signal
        .running(running)
    );

    prbs #(
        .PRBS_WIDTH(PRBS_WIDTH),
        .SEED(23'h123456)
    ) tx_gap_prbs_i (
        .clk(clk),
        .rst_n(rst_n),
        .prbs_seed(tx_gap_prbs_seed),
        .prbs_load_seed(tx_gap_prbs_load_seed),
        .prbs_en(tx_gap_prbs_en),
        .prbs_out(tx_gap_prbs_out)
    );

    prbs #(
        .PRBS_WIDTH(PRBS_WIDTH),
        .SEED(23'h654321)
    ) dram_gap_prbs_i (
        .clk(clk),
        .rst_n(rst_n),
        .prbs_seed(dram_gap_prbs_seed),
        .prbs_load_seed(dram_gap_prbs_load_seed),
        .prbs_en(dram_gap_prbs_en),
        .prbs_out(dram_gap_prbs_out)
    );

    prbs #(
        .PRBS_WIDTH(PRBS_WIDTH),
        .SEED(23'h345678)
    ) read_rd_prbs_i (
        .clk(clk),
        .rst_n(rst_n),
        .prbs_seed(read_rd_prbs_seed),
        .prbs_load_seed(read_rd_prbs_load_seed),
        .prbs_en(read_rd_prbs_en),
        .prbs_out(read_rd_prbs_out)
    );

    initial begin
        clk = 1'b1;
        forever #5 clk = ~clk;
    end

    initial begin
        $dumpfile("sram_dequeue_scheduler_tb.vcd");
        $dumpvars(0, sram_dequeue_scheduler_tb);
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            sram_read_to_tx_in <= #TCQ 1'b0;
            sram_dequeue_tx_port <= #TCQ tx_port_for(0);
            sram_dequeue_tx_start_buffer <= #TCQ tx_start_buffer_for(0);
            sram_dequeue_tx_prefetch_buffer <= #TCQ tx_prefetch_buffer_for(0);
            sram_read_to_tx_first <= #TCQ 1'b1;
            sram_dequeue_tx <= #TCQ 1'b0;
            tx_gap_cnt <= #TCQ 3'd0;
            tx_req_sent <= #TCQ 0;
        end
        else if (running && (tx_req_sent < REQ_NUM)) begin
            if (sram_read_to_tx_in) begin
                if (sram_read_to_tx_rd) begin
                    tx_req_sent <= #TCQ tx_req_sent + 1;

                    if (tx_req_sent < REQ_NUM - 1) begin
                        sram_dequeue_tx_port <= #TCQ tx_port_for(tx_req_sent + 1);
                        sram_dequeue_tx_start_buffer <= #TCQ tx_start_buffer_for(tx_req_sent + 1);
                        sram_dequeue_tx_prefetch_buffer <= #TCQ tx_prefetch_buffer_for(tx_req_sent + 1);
                        sram_read_to_tx_first <= #TCQ (((tx_req_sent + 1) % GROUP_SIZE) == 0);
                        sram_dequeue_tx <= #TCQ (((tx_req_sent + 1) % GROUP_SIZE) == (GROUP_SIZE - 1));

                        if (((tx_req_sent + 1) % GROUP_SIZE) == 0) begin
                            if (tx_gap_cycles == 3'd0) begin
                                sram_read_to_tx_in <= #TCQ 1'b1;
                                tx_gap_cnt <= #TCQ 3'd0;
                            end
                            else begin
                                sram_read_to_tx_in <= #TCQ 1'b0;
                                tx_gap_cnt <= #TCQ tx_gap_cycles;
                            end
                        end
                        else begin
                            sram_read_to_tx_in <= #TCQ 1'b1;
                            tx_gap_cnt <= #TCQ 3'd0;
                        end
                    end
                    else begin
                        sram_read_to_tx_in <= #TCQ 1'b0;
                    end
                end
            end
            else if (tx_gap_cnt > 3'd1) begin
                tx_gap_cnt <= #TCQ tx_gap_cnt - 1'b1;
            end
            else begin
                tx_gap_cnt <= #TCQ 3'd0;
                sram_read_to_tx_in <= #TCQ 1'b1;
            end
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            sram_read_to_dram_in <= #TCQ 1'b0;
            sram_dequeue_dram_port <= #TCQ dram_port_for(0);
            sram_dequeue_dram_start_buffer <= #TCQ dram_start_buffer_for(0);
            sram_read_to_dram_first <= #TCQ 1'b1;
            sram_dequeue_dram <= #TCQ 1'b0;
            dram_gap_cnt <= #TCQ 3'd0;
            dram_req_sent <= #TCQ 0;
        end
        else if (running && (dram_req_sent < REQ_NUM)) begin
            if (sram_read_to_dram_in) begin
                if (sram_read_to_dram_rd) begin
                    dram_req_sent <= #TCQ dram_req_sent + 1;

                    if (dram_req_sent < REQ_NUM - 1) begin
                        sram_dequeue_dram_port <= #TCQ dram_port_for(dram_req_sent + 1);
                        sram_dequeue_dram_start_buffer <= #TCQ dram_start_buffer_for(dram_req_sent + 1);
                        sram_read_to_dram_first <= #TCQ (((dram_req_sent + 1) % GROUP_SIZE) == 0);
                        sram_dequeue_dram <= #TCQ (((dram_req_sent + 1) % GROUP_SIZE) == (GROUP_SIZE - 1));

                        if (((dram_req_sent + 1) % GROUP_SIZE) == 0) begin
                            if (dram_gap_cycles == 3'd0) begin
                                sram_read_to_dram_in <= #TCQ 1'b1;
                                dram_gap_cnt <= #TCQ 3'd0;
                            end
                            else begin
                                sram_read_to_dram_in <= #TCQ 1'b0;
                                dram_gap_cnt <= #TCQ dram_gap_cycles;
                            end
                        end
                        else begin
                            sram_read_to_dram_in <= #TCQ 1'b1;
                            dram_gap_cnt <= #TCQ 3'd0;
                        end
                    end
                    else begin
                        sram_read_to_dram_in <= #TCQ 1'b0;
                    end
                end
            end
            else if (dram_gap_cnt > 3'd1) begin
                dram_gap_cnt <= #TCQ dram_gap_cnt - 1'b1;
            end
            else begin
                dram_gap_cnt <= #TCQ 3'd0;
                sram_read_to_dram_in <= #TCQ 1'b1;
            end
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            tx_req_recv <= #TCQ 0;
            dram_req_recv <= #TCQ 0;
        end
        else if (sram_read_valid && sram_read_rd) begin
            if (sram_read_to_tx_out) begin
                tx_req_recv <= #TCQ tx_req_recv + 1;
            end

            if (sram_read_to_dram_out) begin
                dram_req_recv <= #TCQ dram_req_recv + 1;
            end
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            sram_read_rd <= #TCQ 1'b1;
            sram_read_stall_cnt <= #TCQ 3'd0;
        end
        else begin
            sram_read_rd <= #TCQ 1'b1;
            sram_read_stall_cnt <= #TCQ 3'd0;
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            wbuffer_credit_cycle <= #TCQ 8'd0;
            increase_wbuffer_credit <= #TCQ 1'b0;
        end
        else begin
            wbuffer_credit_cycle <= #TCQ wbuffer_credit_cycle + 1'b1;
            if ((wbuffer_credit_cycle >= 8'd30) &&
                (((wbuffer_credit_cycle - 8'd30) % 4) == 0)) begin
                increase_wbuffer_credit <= #TCQ 1'b1;
            end
            else begin
                increase_wbuffer_credit <= #TCQ 1'b0;
            end
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            cell_credit_cycle <= #TCQ 8'd0;
            increase_cell_tx_fifo_credit <= #TCQ 1'b0;
        end
        else begin
            cell_credit_cycle <= #TCQ cell_credit_cycle + 1'b1;
            if ((cell_credit_cycle >= 8'd42) &&
                (((cell_credit_cycle - 8'd42) % 5) == 0)) begin
                increase_cell_tx_fifo_credit <= #TCQ 1'b1;
            end
            else begin
                increase_cell_tx_fifo_credit <= #TCQ 1'b0;
            end
        end
    end

    initial begin : tb_main
        rst_n = 1'b0;
        sram_read_to_tx_in = 1'b0;
        sram_dequeue_tx_port = {PORT_WIDTH{1'b0}};
        sram_dequeue_tx_start_buffer = {SRAM_ADDR_WIDTH{1'b0}};
        sram_dequeue_tx_prefetch_buffer = {PREFETCH_ADDR_WIDTH{1'b0}};
        sram_read_to_tx_first = 1'b0;
        sram_dequeue_tx = 1'b0;

        sram_read_to_dram_in = 1'b0;
        sram_dequeue_dram_port = {PORT_WIDTH{1'b0}};
        sram_dequeue_dram_start_buffer = {SRAM_ADDR_WIDTH{1'b0}};
        sram_read_to_dram_first = 1'b0;
        sram_dequeue_dram = 1'b0;
        sram_read_rd = 1'b1;

        increase_wbuffer_credit = 1'b0;
        increase_cell_tx_fifo_credit = 1'b0;

        tx_gap_prbs_seed = 23'h13579b;
        tx_gap_prbs_load_seed = 1'b0;
        tx_gap_prbs_en = 1'b0;
        dram_gap_prbs_seed = 23'h2468ac;
        dram_gap_prbs_load_seed = 1'b0;
        dram_gap_prbs_en = 1'b0;
        read_rd_prbs_seed = 23'h1bcdef;
        read_rd_prbs_load_seed = 1'b0;
        read_rd_prbs_en = 1'b0;

        tx_gap_cnt = 3'd0;
        dram_gap_cnt = 3'd0;
        sram_read_stall_cnt = 3'd0;
        tx_req_sent = 0;
        dram_req_sent = 0;
        tx_req_recv = 0;
        dram_req_recv = 0;
        wbuffer_credit_cycle = 8'd0;
        cell_credit_cycle = 8'd0;

        #11;
        rst_n = 1'b1;
        sram_read_rd = 1'b1;
        tx_gap_prbs_load_seed = 1'b1;
        dram_gap_prbs_load_seed = 1'b1;
        read_rd_prbs_load_seed = 1'b1;

        #10;
        tx_gap_prbs_load_seed = 1'b0;
        dram_gap_prbs_load_seed = 1'b0;
        read_rd_prbs_load_seed = 1'b0;
        tx_gap_prbs_en = 1'b1;
        dram_gap_prbs_en = 1'b1;
        read_rd_prbs_en = 1'b1;

        wait ((tx_req_recv == REQ_NUM) && (dram_req_recv == REQ_NUM));
        #1000;
        $finish;
    end

endmodule
