`timescale 1ns / 1ps

// Focused test for the shared step -> right-shift DT table and VOQ state
// transitions. Queue/cell counters are injected through the DUT hierarchy.
module bbm_dt_evict_table_tb;
    localparam PORT_NUM = 2;
    localparam PORT_WIDTH = 1;
    localparam SRAM_ADDR_WIDTH = 10;
    localparam VOQ_DEPTH_WIDTH = 12;
    localparam RANK_WIDTH = 16;
    localparam STABLE = 1'b0;
    localparam CONGEST = 1'b1;
    localparam LOW_EVICT_TH = 256;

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
        .LOW_EVICT_TH(LOW_EVICT_TH),
        .TCQ(1)
    ) dut (
        .clk(clk), .rst_n(rst_n), .d_evict_th(d_evict_th),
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

    task automatic check_step_table;
        input integer table_index;
        input integer expected_shift;
        begin
            if (dut.dt_evict_th_table[table_index] !== expected_shift[1:0])
                $fatal(1, "DT table[%0d] expected shift=%0d got=%0d", table_index,
                       expected_shift, dut.dt_evict_th_table[table_index]);
        end
    endtask

    initial begin
        $dumpfile("bbm_dt_evict_table_tb.vcd");
        $dumpvars(0, bbm_dt_evict_table_tb);
        repeat (2) @(posedge clk);
        rst_n = 1'b1;
        @(posedge clk);
        #2;

        if (d_evict_th !== LOW_EVICT_TH) begin
            $fatal(1, "LOW_EVICT_TH expected %0d got %0d",
                   LOW_EVICT_TH, d_evict_th);
        end

        // 0/15 -> shift 0, 16/31 -> shift 2, 32/95 -> shift 1,
        // and 96/255 -> shift 0.
        check_step_table(0, 0);
        check_step_table(15, 0);
        check_step_table(16, 2);
        check_step_table(31, 2);
        check_step_table(32, 1);
        check_step_table(95, 1);
        check_step_table(96, 0);
        check_step_table(255, 0);

        // free_sram_cells=400 gives thresholds 400, 200, and 100.
        dut.free_sram_cells_reg = 400;
        check_state(0,  0, 500, 400, STABLE, STABLE);
        check_state(0,  0, 500, 401, STABLE, CONGEST);
        check_state(0, 16, 500, 100, STABLE, STABLE);
        check_state(0, 16, 500, 101, STABLE, CONGEST);
        check_state(1, 32, 500, 200, STABLE, STABLE);
        check_state(1, 32, 500, 201, STABLE, CONGEST);

        // Total VOQ length is a strict prerequisite for STABLE -> CONGEST.
        check_state(1, 95, LOW_EVICT_TH, 500, STABLE, STABLE);
        check_state(1, 95, LOW_EVICT_TH + 1, 500, STABLE, CONGEST);

        // CONGEST -> STABLE only depends on total VOQ length.
        check_state(0, 16, LOW_EVICT_TH + 1, 500, CONGEST, CONGEST);
        check_state(0, 16, LOW_EVICT_TH, 500, CONGEST, STABLE);

        $display("bbm_dt_evict_table_tb: PASS");
        $finish;
    end
endmodule
