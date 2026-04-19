module tb_pifo();

    parameter NUMPIFO = 8;
    parameter BITPORT = 2;
    parameter BITPRIO = 8;
    parameter BITDATA = 16;
    parameter CLK_PERIOD = 10;

    reg clk;
    reg rst;

    reg pop_0;
    reg [BITPORT-1:0] oprt_0;
    wire ovld_0;
    wire [BITPRIO-1:0] opri_0;
    wire [BITDATA-1:0] odout_0;

    reg push_1;
    reg [BITPORT-1:0] uprt_1;
    reg [BITPRIO-1:0] upri_1;
    reg [BITDATA-1:0] udin_1;

    wire [BITPRIO-1:0] pf_prio_median;

    reg [BITDATA-1:0] model_data [0:NUMPIFO-1];
    reg [BITPRIO-1:0] model_prio [0:NUMPIFO-1];
    reg [BITPORT-1:0] model_port [0:NUMPIFO-1];

    integer model_count;
    integer error_count;

    always #(CLK_PERIOD/2) clk = ~clk;

    pifo #(
        .NUMPIFO(NUMPIFO),
        .BITPORT(BITPORT),
        .BITPRIO(BITPRIO),
        .BITDATA(BITDATA)
    ) UUT (
        .clk(clk),
        .rst(rst),
        .pop_0(pop_0),
        .oprt_0(oprt_0),
        .ovld_0(ovld_0),
        .opri_0(opri_0),
        .odout_0(odout_0),
        .push_1(push_1),
        .uprt_1(uprt_1),
        .upri_1(upri_1),
        .udin_1(udin_1),
        .pf_prio_median(pf_prio_median)
    );

    task automatic reset_model;
        integer i;
        begin
            model_count = 0;
            for (i = 0; i < NUMPIFO; i = i + 1) begin
                model_data[i] = '0;
                model_prio[i] = '0;
                model_port[i] = '0;
            end
        end
    endtask

    task automatic model_check_median;
        reg [BITPRIO-1:0] expected_median;
        begin
            if (model_count > 0) begin
                expected_median = model_prio[model_count >> 1];
                if (pf_prio_median !== expected_median) begin
                    $display(
                        "ERROR: median mismatch expected=%0d got=%0d count=%0d",
                        expected_median,
                        pf_prio_median,
                        model_count
                    );
                    error_count = error_count + 1;
                end
            end
        end
    endtask

    task automatic model_push;
        input [BITDATA-1:0] data;
        input [BITPRIO-1:0] prio;
        input [BITPORT-1:0] port;
        integer insert_idx;
        integer i;
        begin
            if (model_count >= NUMPIFO) begin
                $display("ERROR: model overflow when pushing data=%0d prio=%0d port=%0d", data, prio, port);
                error_count = error_count + 1;
            end
            else begin
                insert_idx = model_count;
                for (i = 0; i < model_count; i = i + 1) begin
                    if ((insert_idx == model_count) && (model_prio[i] > prio)) begin
                        insert_idx = i;
                    end
                end

                for (i = model_count; i > insert_idx; i = i - 1) begin
                    model_data[i] = model_data[i-1];
                    model_prio[i] = model_prio[i-1];
                    model_port[i] = model_port[i-1];
                end

                model_data[insert_idx] = data;
                model_prio[insert_idx] = prio;
                model_port[insert_idx] = port;
                model_count = model_count + 1;
            end
        end
    endtask

    task automatic model_find_pop;
        input [BITPORT-1:0] port;
        output integer hit;
        output integer idx;
        integer i;
        begin
            hit = 0;
            idx = -1;
            for (i = 0; i < model_count; i = i + 1) begin
                if ((hit == 0) && (model_port[i] == port)) begin
                    hit = 1;
                    idx = i;
                end
            end
        end
    endtask

    task automatic model_remove;
        input integer idx;
        integer i;
        begin
            if ((idx < 0) || (idx >= model_count)) begin
                $display("ERROR: invalid remove index %0d for model_count=%0d", idx, model_count);
                error_count = error_count + 1;
            end
            else begin
                for (i = idx; i < model_count - 1; i = i + 1) begin
                    model_data[i] = model_data[i+1];
                    model_prio[i] = model_prio[i+1];
                    model_port[i] = model_port[i+1];
                end
                model_count = model_count - 1;
                model_data[model_count] = '0;
                model_prio[model_count] = '0;
                model_port[model_count] = '0;
            end
        end
    endtask

    task automatic push_entry;
        input [BITDATA-1:0] data;
        input [BITPRIO-1:0] prio;
        input [BITPORT-1:0] port;
        begin
            @(negedge clk);
            push_1 <= 1'b1;
            udin_1 <= data;
            upri_1 <= prio;
            uprt_1 <= port;

            @(negedge clk);
            push_1 <= 1'b0;
            udin_1 <= '0;
            upri_1 <= '0;
            uprt_1 <= '0;

            @(negedge clk);
            model_push(data, prio, port);
            model_check_median();
        end
    endtask

    task automatic pop_expect_hit;
        input [BITPORT-1:0] port;
        integer hit;
        integer idx;
        reg [BITDATA-1:0] expected_data;
        reg [BITPRIO-1:0] expected_prio;
        begin
            model_find_pop(port, hit, idx);
            if (hit == 0) begin
                $display("ERROR: expected a pop hit on port %0d, but model is empty for that port", port);
                error_count = error_count + 1;
                return;
            end

            expected_data = model_data[idx];
            expected_prio = model_prio[idx];

            @(negedge clk);
            pop_0 <= 1'b1;
            oprt_0 <= port;

            @(negedge clk);
            if (!ovld_0) begin
                $display("ERROR: missing pop valid for port %0d", port);
                error_count = error_count + 1;
            end
            else if ((odout_0 !== expected_data) || (opri_0 !== expected_prio)) begin
                $display(
                    "ERROR: pop mismatch on port %0d expected data=%0d prio=%0d got data=%0d prio=%0d",
                    port,
                    expected_data,
                    expected_prio,
                    odout_0,
                    opri_0
                );
                error_count = error_count + 1;
            end

            pop_0 <= 1'b0;

            @(negedge clk);
            model_remove(idx);
            model_check_median();
        end
    endtask

    task automatic pop_expect_miss;
        input [BITPORT-1:0] port;
        begin
            @(negedge clk);
            pop_0 <= 1'b1;
            oprt_0 <= port;

            @(negedge clk);
            if (ovld_0) begin
                $display(
                    "ERROR: unexpected pop hit on port %0d data=%0d prio=%0d",
                    port,
                    odout_0,
                    opri_0
                );
                error_count = error_count + 1;
            end

            pop_0 <= 1'b0;
            @(negedge clk);
        end
    endtask

    task automatic pop_push_same_cycle;
        input [BITPORT-1:0] pop_port;
        input [BITDATA-1:0] push_data;
        input [BITPRIO-1:0] push_prio;
        input [BITPORT-1:0] push_port;
        integer hit;
        integer idx;
        reg [BITDATA-1:0] expected_data;
        reg [BITPRIO-1:0] expected_prio;
        begin
            model_find_pop(pop_port, hit, idx);
            if (hit == 0) begin
                $display("ERROR: expected a pop hit on port %0d before overlap test", pop_port);
                error_count = error_count + 1;
                return;
            end

            expected_data = model_data[idx];
            expected_prio = model_prio[idx];

            @(negedge clk);
            pop_0 <= 1'b1;
            oprt_0 <= pop_port;
            push_1 <= 1'b1;
            udin_1 <= push_data;
            upri_1 <= push_prio;
            uprt_1 <= push_port;

            @(negedge clk);
            if (!ovld_0) begin
                $display("ERROR: missing overlap pop valid on port %0d", pop_port);
                error_count = error_count + 1;
            end
            else if ((odout_0 !== expected_data) || (opri_0 !== expected_prio)) begin
                $display(
                    "ERROR: overlap pop mismatch expected data=%0d prio=%0d got data=%0d prio=%0d",
                    expected_data,
                    expected_prio,
                    odout_0,
                    opri_0
                );
                error_count = error_count + 1;
            end

            pop_0 <= 1'b0;
            push_1 <= 1'b0;
            udin_1 <= '0;
            upri_1 <= '0;
            uprt_1 <= '0;

            @(negedge clk);
            model_remove(idx);
            model_push(push_data, push_prio, push_port);
            model_check_median();
        end
    endtask

    task automatic pop_burst_expect;
        input [BITPORT-1:0] port;
        input integer count;
        reg [BITDATA-1:0] expected_data [0:NUMPIFO-1];
        reg [BITPRIO-1:0] expected_prio [0:NUMPIFO-1];
        integer hit;
        integer idx;
        integer i;
        integer burst_ready;
        begin
            burst_ready = 1;
            for (i = 0; (i < count) && burst_ready; i = i + 1) begin
                model_find_pop(port, hit, idx);
                if (hit == 0) begin
                    $display(
                        "ERROR: expected burst pop hit %0d/%0d on port %0d, but model has no entry",
                        i + 1,
                        count,
                        port
                    );
                    error_count = error_count + 1;
                    burst_ready = 0;
                end
                else begin
                    expected_data[i] = model_data[idx];
                    expected_prio[i] = model_prio[idx];
                    model_remove(idx);
                end
            end

            if (!burst_ready) begin
                return;
            end

            @(negedge clk);
            pop_0 <= 1'b1;
            oprt_0 <= port;

            for (i = 0; i < count; i = i + 1) begin
                @(negedge clk);
                if (!ovld_0) begin
                    $display(
                        "ERROR: missing burst pop valid %0d/%0d on port %0d",
                        i + 1,
                        count,
                        port
                    );
                    error_count = error_count + 1;
                end
                else if ((odout_0 !== expected_data[i]) || (opri_0 !== expected_prio[i])) begin
                    $display(
                        "ERROR: burst pop mismatch %0d/%0d expected data=%0d prio=%0d got data=%0d prio=%0d",
                        i + 1,
                        count,
                        expected_data[i],
                        expected_prio[i],
                        odout_0,
                        opri_0
                    );
                    error_count = error_count + 1;
                end
            end

            pop_0 <= 1'b0;

            @(negedge clk);
            model_check_median();
        end
    endtask

    task automatic pop_burst_expect_tail_miss;
        input [BITPORT-1:0] port;
        input integer hit_count;
        input integer miss_count;
        reg [BITDATA-1:0] expected_data [0:NUMPIFO-1];
        reg [BITPRIO-1:0] expected_prio [0:NUMPIFO-1];
        integer hit;
        integer idx;
        integer i;
        integer burst_ready;
        begin
            burst_ready = 1;
            for (i = 0; (i < hit_count) && burst_ready; i = i + 1) begin
                model_find_pop(port, hit, idx);
                if (hit == 0) begin
                    $display(
                        "ERROR: expected hit %0d/%0d before tail misses on port %0d, but model has no entry",
                        i + 1,
                        hit_count,
                        port
                    );
                    error_count = error_count + 1;
                    burst_ready = 0;
                end
                else begin
                    expected_data[i] = model_data[idx];
                    expected_prio[i] = model_prio[idx];
                    model_remove(idx);
                end
            end

            if (!burst_ready) begin
                return;
            end

            @(negedge clk);
            pop_0 <= 1'b1;
            oprt_0 <= port;

            for (i = 0; i < hit_count; i = i + 1) begin
                @(negedge clk);
                if (!ovld_0) begin
                    $display(
                        "ERROR: missing burst pop valid %0d/%0d on port %0d before tail misses",
                        i + 1,
                        hit_count,
                        port
                    );
                    error_count = error_count + 1;
                end
                else if ((odout_0 !== expected_data[i]) || (opri_0 !== expected_prio[i])) begin
                    $display(
                        "ERROR: burst pop mismatch %0d/%0d expected data=%0d prio=%0d got data=%0d prio=%0d",
                        i + 1,
                        hit_count,
                        expected_data[i],
                        expected_prio[i],
                        odout_0,
                        opri_0
                    );
                    error_count = error_count + 1;
                end
            end

            for (i = 0; i < miss_count; i = i + 1) begin
                @(negedge clk);
                if (ovld_0) begin
                    $display(
                        "ERROR: expected tail miss %0d/%0d on port %0d, got data=%0d prio=%0d",
                        i + 1,
                        miss_count,
                        port,
                        odout_0,
                        opri_0
                    );
                    error_count = error_count + 1;
                end
            end

            pop_0 <= 1'b0;

            @(negedge clk);
            model_check_median();
        end
    endtask

    initial begin
        clk = 1'b1;
        rst = 1'b1;
        pop_0 = 1'b0;
        oprt_0 = '0;
        push_1 = 1'b0;
        uprt_1 = '0;
        upri_1 = '0;
        udin_1 = '0;
        error_count = 0;
        reset_model();

        repeat (4) @(posedge clk);
        rst = 1'b0;
        repeat (3) @(negedge clk);

        $display("========== pifo test begin ==========");

        // Test 1: continuous pushes followed by continuous pops preserve
        // priority order on the same port.
        @(negedge clk);
        push_1 <= 1'b1;
        udin_1 <= 16'h5051;
        upri_1 <= 8'd5;
        uprt_1 <= 2'd0;

        @(negedge clk);
        udin_1 <= 16'h2021;
        upri_1 <= 8'd2;
        uprt_1 <= 2'd0;

        @(negedge clk);
        udin_1 <= 16'h6061;
        upri_1 <= 8'd6;
        uprt_1 <= 2'd0;

        @(negedge clk);
        udin_1 <= 16'h1011;
        upri_1 <= 8'd1;
        uprt_1 <= 2'd0;

        @(negedge clk);
        push_1 <= 1'b0;
        udin_1 <= '0;
        upri_1 <= '0;
        uprt_1 <= '0;

        @(negedge clk);
        model_push(16'h5051, 8'd5, 2'd0);
        model_push(16'h2021, 8'd2, 2'd0);
        model_push(16'h6061, 8'd6, 2'd0);
        model_push(16'h1011, 8'd1, 2'd0);
        model_check_median();

        pop_burst_expect(2'd0, 4);
        pop_expect_miss(2'd0);

        // Test 2: continuous pops can exceed the number of queued entries.
        push_entry(16'h4444, 8'd4, 2'd0);
        push_entry(16'h1111, 8'd1, 2'd0);
        push_entry(16'h3333, 8'd3, 2'd0);
        pop_burst_expect_tail_miss(2'd0, 3, 2);
        pop_expect_miss(2'd0);

        // Test 3: pop filters by port, not just by global queue head.
        push_entry(16'h1010, 8'd2, 2'd1);
        push_entry(16'h2020, 8'd4, 2'd0);
        push_entry(16'h3030, 8'd1, 2'd1);
        pop_expect_hit(2'd0);
        pop_expect_hit(2'd1);
        pop_expect_hit(2'd1);
        pop_expect_miss(2'd0);
        pop_expect_miss(2'd1);

        // Test 4: equal-priority entries preserve insertion order.
        push_entry(16'h1111, 8'd7, 2'd0);
        push_entry(16'h2222, 8'd7, 2'd0);
        push_entry(16'h3333, 8'd7, 2'd0);
        pop_expect_hit(2'd0);
        pop_expect_hit(2'd0);
        pop_expect_hit(2'd0);

        // Test 5: a same-cycle push and pop returns the old head, then commits
        // the new push into the reordered queue.
        push_entry(16'h5050, 8'd5, 2'd0);
        push_entry(16'h9090, 8'd9, 2'd0);
        pop_push_same_cycle(2'd0, 16'h2020, 8'd2, 2'd0);
        pop_expect_hit(2'd0);
        pop_expect_hit(2'd0);
        pop_expect_miss(2'd0);

        if (error_count == 0) begin
            $display("PASS: pifo tests passed");
        end
        else begin
            $display("FAIL: pifo tests found %0d errors", error_count);
        end

        #(CLK_PERIOD * 5);
        $finish;
    end

endmodule
