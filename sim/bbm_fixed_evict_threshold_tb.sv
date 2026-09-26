`timescale 1ns / 1ps

// Fixed total-VOQ threshold and admission regression for motivation 1.
// Queue/cell counters are injected through the DUT hierarchy.
module bbm_fixed_evict_threshold_tb;
    localparam PORT_NUM = 2;
    localparam PORT_WIDTH = 1;
    localparam SRAM_ADDR_WIDTH = 10;
    localparam VOQ_DEPTH_WIDTH = 12;
    localparam RANK_WIDTH = 16;
    localparam STABLE = 1'b0;
    localparam CONGEST = 1'b1;
    localparam LOW_EVICT_TH = 64;

    reg clk = 1'b0;
    reg rst_n = 1'b0;
    reg sram_enqueue = 1'b0;
    reg sram_write_en = 1'b0;
    reg [PORT_WIDTH-1:0] sram_enqueue_port = 1'b0;
    reg sram_dequeue = 1'b0;
    reg sram_read_en = 1'b0;
    reg [PORT_WIDTH-1:0] sram_dequeue_port = 1'b0;
    reg sram_dequeue_to_dram = 1'b0;
    reg dram_enqueue = 1'b0;
    reg dram_write_en = 1'b0;
    reg [PORT_WIDTH-1:0] dram_enqueue_port = 1'b0;
    reg dram_dequeue = 1'b0;
    reg dram_read_en = 1'b0;
    reg [PORT_WIDTH-1:0] dram_dequeue_port = 1'b0;
    reg pkt_drop = 1'b0;
    reg admission_request = 1'b0;
    reg [4:0] admission_cell_num = 5'd0;
    reg [PORT_WIDTH-1:0] admission_port = 1'b0;

    wire [SRAM_ADDR_WIDTH:0] d_evict_th;
    wire voq_state [0:PORT_NUM-1];
    wire [RANK_WIDTH-1:0] step [0:PORT_NUM-1];

    always #5 clk = ~clk;

    congestion_manager #(
        .PORT_NUM(PORT_NUM),
        .PORT_WIDTH(PORT_WIDTH),
        .SRAM_ADDR_WIDTH(SRAM_ADDR_WIDTH),
        .PD_NUM_WIDTH(16),
        .CELL_NUM_WIDTH(5),
        .DRAM_BUCKET_ADDR_WIDTH(8),
        .VOQ_DEPTH_WIDTH(VOQ_DEPTH_WIDTH),
        .RANK_WIDTH(RANK_WIDTH),
        .TCQ(1)
    ) dut (
        .clk(clk), .rst_n(rst_n), .d_evict_th(d_evict_th),
        .d_drop_th(), .total_pkt(), .accepted_pkt(), .dropped_pkt(),
        .total_dropped_pkt(), .sram_usage(), .dram_usage(),
        .free_sram_cells(), .sram_voq_len(), .voq_len(), .dram_voq_len(),
        .admission_grant_map(), .current_rank(), .running(),
        .voq_state(voq_state),
        .sram_enqueue(sram_enqueue), .sram_write_en(sram_write_en),
        .sram_enqueue_port(sram_enqueue_port), .sram_dequeue(sram_dequeue),
        .sram_read_en(sram_read_en), .sram_dequeue_port(sram_dequeue_port),
        .sram_dequeue_to_dram(sram_dequeue_to_dram),
        .dram_enqueue(dram_enqueue), .dram_write_en(dram_write_en),
        .dram_enqueue_port(dram_enqueue_port), .dram_dequeue(dram_dequeue),
        .dram_read_en(dram_read_en), .dram_dequeue_port(dram_dequeue_port),
        .pkt_drop(pkt_drop), .admission_request(admission_request),
        .admission_cell_num(admission_cell_num), .admission_port(admission_port),
        .wbuffer_usage(9'd0), .min_rank(16'd0), .median_rank(16'hffff),
        .step(step)
    );

    task automatic check_state;
        input integer voq;
        input integer step_value;
        input integer total_value;
        input integer sram_value;
        input reg initial_state;
        input reg expected_state;
        begin
            @(negedge clk);
            dut.step[voq] = step_value;
            dut.voq_len_reg[voq] = total_value;
            dut.sram_voq_len_reg[voq] = sram_value;
            dut.voq_state_reg[voq] = initial_state;
            @(posedge clk);
            #2;
            if (voq_state[voq] !== expected_state)
                $fatal(1, "state mismatch: voq=%0d step=%0d total=%0d sram=%0d expected=%b got=%b",
                       voq, step_value, total_value, sram_value,
                       expected_state, voq_state[voq]);
        end
    endtask

    task automatic check_admission;
        input integer total_value;
        input [1:0] expected_decision;
        begin
            check_state(0, 16, total_value, total_value, STABLE,
                        total_value > LOW_EVICT_TH ? CONGEST : STABLE);
            @(negedge clk);
            admission_cell_num = 4;
            admission_port = 0;
            admission_request = 1;
            @(posedge clk);
            #2;
            if (dut.admission_grant_map[0] !== expected_decision)
                $fatal(1, "total=%0d admission expected=%b got=%b",
                       total_value, expected_decision, dut.admission_grant_map[0]);
            @(negedge clk);
            admission_request = 0;
        end
    endtask

    integer step_case;
    integer free_case;
    integer total_case;
    integer checked = 0;
    initial begin
        repeat (3) @(negedge clk);
        for (integer p = 0; p < PORT_NUM; p = p + 1)
            if (voq_state[p] !== STABLE) $fatal(1, "reset state");
        rst_n = 1;
        if (d_evict_th !== LOW_EVICT_TH)
            $fatal(1, "default threshold expected 64 cells, got %0d", d_evict_th);

        // Sweep every old table address, two free-SRAM extremes, and both
        // sides of the strict boundary, including total=64 exactly.
        for (step_case = 0; step_case < 256; step_case = step_case + 1) begin
            for (free_case = 0; free_case < 2; free_case = free_case + 1) begin
                dut.free_sram_cells_reg = free_case ? 1000 : 1;
                for (total_case = 63; total_case <= 65; total_case = total_case + 1) begin
                    // Only 16 cells in SRAM: remaining cells are in DRAM.
                    check_state(0, step_case, total_case, 16, STABLE,
                                total_case > 64 ? CONGEST : STABLE);
                    check_state(1, step_case, total_case, 16, CONGEST,
                                total_case > 64 ? CONGEST : STABLE);
                    checked = checked + 2;
                end
            end
        end
        // All-SRAM and all-DRAM queue occupancy use the same total threshold.
        check_state(0, 0, 65, 65, STABLE, CONGEST);
        check_state(0, 255, 65, 0, STABLE, CONGEST);
        check_state(1, 16, 0, 0, CONGEST, STABLE);

        @(negedge clk);
        dut.sram_only_flags[1] = 1;
        check_state(1, 16, 65, 65, STABLE, STABLE);
        @(negedge clk);
        dut.sram_only_flags[1] = 0;
        dut.free_sram_cells_reg = 1000;
        check_admission(64, 2'b10);
        check_admission(65, 2'b11);

        @(negedge clk);
        rst_n = 0;
        repeat (3) @(negedge clk);
        for (integer p = 0; p < PORT_NUM; p = p + 1)
            if (voq_state[p] !== STABLE) $fatal(1, "reset reload state");
        $display("bbm_fixed_evict_threshold_tb: PASS (%0d boundary cases, mixed occupancy, SRAM-only, admission, reset)", checked);
        $finish;
    end
endmodule
