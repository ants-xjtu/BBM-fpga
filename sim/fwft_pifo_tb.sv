module tb_fwft_pifo();

    parameter DATA_WIDTH = 8;
    parameter DEPTH = 16;
    parameter BATCH = 4;
    parameter RANK_WIDTH = 16;
    parameter CLK_PERIOD = 10;
    localparam MAX_EXPECTED = 16;

    reg clk;
    reg rst_n;
    wire [DATA_WIDTH-1:0] rdata;
    wire [RANK_WIDTH-1:0] rrank;
    wire rdata_valid;
    reg rdata_rd;
    reg [DATA_WIDTH-1:0] wdata;
    reg [RANK_WIDTH-1:0] wrank;
    reg wdata_valid;
    wire [RANK_WIDTH-1:0] current_rank_median;

    reg [DATA_WIDTH-1:0] expected_data [0:MAX_EXPECTED-1];
    reg [RANK_WIDTH-1:0] expected_rank [0:MAX_EXPECTED-1];
    integer expected_count;
    integer read_count;
    integer error_count;

    wire d_pop;
    wire d_pop_valid;
    wire [DATA_WIDTH-1:0] d_pop_data;
    wire [RANK_WIDTH-1:0] d_pop_rank;

    always #(CLK_PERIOD/2) clk = ~clk;

    fwft_pifo #(
        .DATA_WIDTH(DATA_WIDTH),
        .DEPTH(DEPTH),
        .BATCH(BATCH),
        .RANK_WIDTH(RANK_WIDTH)
    ) uut (
        .d_pop(d_pop),
        .d_pop_valid(d_pop_valid),
        .d_pop_data(d_pop_data),
        .d_pop_rank(d_pop_rank),
        .clk(clk),
        .rst_n(rst_n),
        .rdata(rdata),
        .rrank(rrank),
        .rdata_valid(rdata_valid),
        .rdata_rd(rdata_rd),
        .wdata(wdata),
        .wrank(wrank),
        .wdata_valid(wdata_valid),
        .current_rank_median(current_rank_median)
    );

    task automatic reset_scoreboard;
        begin
            expected_count = 0;
            read_count = 0;
        end
    endtask

    task automatic queue_expected;
        input [DATA_WIDTH-1:0] data;
        input [RANK_WIDTH-1:0] rank;
        begin
            expected_data[expected_count] = data;
            expected_rank[expected_count] = rank;
            expected_count = expected_count + 1;
        end
    endtask

    task automatic push_entry;
        input [DATA_WIDTH-1:0] data;
        input [RANK_WIDTH-1:0] rank;
        begin
            @(negedge clk);
            wdata <= data;
            wrank <= rank;
            wdata_valid <= 1'b1;

            @(negedge clk);
            wdata_valid <= 1'b0;
            wdata <= 'b0;
            wrank <= 'b0;
        end
    endtask

    task automatic wait_for_reads;
        input integer target_count;
        integer timeout;
        begin
            timeout = 0;
            while ((read_count < target_count) && (timeout < 200)) begin
                @(posedge clk);
                timeout = timeout + 1;
            end

            if (read_count < target_count) begin
                $display("ERROR: timed out waiting for %0d reads, got %0d", target_count, read_count);
                error_count = error_count + 1;
                $finish;
            end
        end
    endtask

    task automatic check_median;
        input [RANK_WIDTH-1:0] expected_median;
        begin
            @(negedge clk);
            if (current_rank_median !== expected_median) begin
                $display(
                    "ERROR: median rank mismatch, expected %0d got %0d",
                    expected_median,
                    current_rank_median
                );
                error_count = error_count + 1;
            end
        end
    endtask

    task automatic expect_empty;
        integer idle_cycles;
        begin
            for (idle_cycles = 0; idle_cycles < 4; idle_cycles = idle_cycles + 1) begin
                @(negedge clk);
                if (rdata_valid) begin
                    $display("ERROR: expected empty prefetch, but rdata_valid stayed high");
                    error_count = error_count + 1;
                    return;
                end
            end
        end
    endtask

    always @(posedge clk) begin
        if (rst_n && rdata_rd && rdata_valid) begin
            if (read_count >= expected_count) begin
                $display("ERROR: unexpected read data=%0d rank=%0d", rdata, rrank);
                error_count = error_count + 1;
            end
            else if ((rdata !== expected_data[read_count]) || (rrank !== expected_rank[read_count])) begin
                $display(
                    "ERROR: read[%0d] expected data=%0d rank=%0d, got data=%0d rank=%0d",
                    read_count,
                    expected_data[read_count],
                    expected_rank[read_count],
                    rdata,
                    rrank
                );
                error_count = error_count + 1;
            end

            read_count = read_count + 1;
        end
    end

    initial begin
        clk = 1'b1;
        rst_n = 1'b0;
        wdata = 'b0;
        wrank = 'b0;
        wdata_valid = 1'b0;
        rdata_rd = 1'b0;
        error_count = 0;
        reset_scoreboard();

        #(CLK_PERIOD * 4);
        rst_n = 1'b1;
        @(negedge clk);

        $display("========== fwft_pifo direct-push test begin ==========");

        // Test 1: the first enqueued item is prefetched immediately. Later
        // lower-rank entries remain ordered in the wrapped PIFO.
        queue_expected(8'hA0, 16'd4);
        queue_expected(8'hB0, 16'd1);
        queue_expected(8'hC0, 16'd3);

        push_entry(8'hA0, 16'd4);
        push_entry(8'hB0, 16'd1);
        push_entry(8'hC0, 16'd3);

        repeat (4) @(posedge clk);
        check_median(16'd3);

        @(negedge clk);
        rdata_rd = 1'b1;
        wait_for_reads(expected_count);
        @(negedge clk);
        rdata_rd = 1'b0;
        expect_empty();

        // Test 2: overlap reads with later pushes.
        reset_scoreboard();
        queue_expected(8'h22, 16'd2);
        queue_expected(8'h33, 16'd5);
        queue_expected(8'h11, 16'd7);

        push_entry(8'h22, 16'd2);
        push_entry(8'h33, 16'd5);
        repeat (4) @(posedge clk);

        @(negedge clk);
        rdata_rd = 1'b1;
        fork
            begin
                wait_for_reads(expected_count);
            end
            begin
                repeat (2) @(posedge clk);
                push_entry(8'h11, 16'd7);
            end
        join
        @(negedge clk);
        rdata_rd = 1'b0;
        expect_empty();

        if (error_count == 0) begin
            $display("PASS: fwft_pifo direct-push tests passed");
        end
        else begin
            $display("FAIL: fwft_pifo direct-push tests found %0d errors", error_count);
        end

        #(1000);
        $finish;
    end

endmodule
