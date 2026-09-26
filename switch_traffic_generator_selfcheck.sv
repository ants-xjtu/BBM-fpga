`timescale 1ns/1ps

module switch_traffic_generator_selfcheck;
    localparam integer W = 4096;
    reg clk = 0;
    always #5 clk = ~clk;
    reg rst_n = 0;
    reg start_traffic = 0;
    reg next_pkt_out = 1;
    reg cell_rd = 1;
    wire [2:0] port_out;
    wire [4:0] cell_num_out;
    wire pkt_valid_out;
    wire [W-1:0] cell_out;
    wire cell_valid_out;
    wire d_pkt_valid [0:7];

    switch_traffic_generator dut (
        .d_pkt_valid(d_pkt_valid), .clk(clk), .rst_n(rst_n),
        .start_traffic(start_traffic), .port_out(port_out),
        .cell_num_out(cell_num_out), .pkt_valid_out(pkt_valid_out),
        .next_pkt_out(next_pkt_out), .cell_out(cell_out),
        .cell_valid_out(cell_valid_out), .cell_rd(cell_rd));

    integer errors = 0;
    integer i;
    integer seen_mask;
    integer samples;
    reg [22:0] seed_sample;
    reg [22:0] held_prbs;
    reg [2:0] held_gnt;

    task fail(input string msg);
        begin errors = errors + 1; $display("FAIL: %s", msg); end
    endtask

    task force_all_inputs;
        begin
            force dut.pkt_valid[0] = 1'b1; force dut.port[0] = 3'd0; force dut.cell_num[0] = 5'd3;
            force dut.pkt_valid[1] = 1'b1; force dut.port[1] = 3'd1; force dut.cell_num[1] = 5'd3;
            force dut.pkt_valid[2] = 1'b1; force dut.port[2] = 3'd2; force dut.cell_num[2] = 5'd3;
            force dut.pkt_valid[3] = 1'b1; force dut.port[3] = 3'd3; force dut.cell_num[3] = 5'd3;
            force dut.pkt_valid[4] = 1'b0; force dut.pkt_valid[5] = 1'b0;
            force dut.pkt_valid[6] = 1'b0; force dut.pkt_valid[7] = 1'b0;
        end
    endtask

    task release_inputs;
        begin
            release dut.pkt_valid[0]; release dut.pkt_valid[1]; release dut.pkt_valid[2]; release dut.pkt_valid[3];
            release dut.pkt_valid[4]; release dut.pkt_valid[5]; release dut.pkt_valid[6]; release dut.pkt_valid[7];
            release dut.port[0]; release dut.port[1]; release dut.port[2]; release dut.port[3];
            release dut.cell_num[0]; release dut.cell_num[1]; release dut.cell_num[2]; release dut.cell_num[3];
        end
    endtask

    initial begin
        // Reset must load the documented 23-bit seed.
        repeat (3) @(posedge clk);
        #1;
        if (dut.random_state !== 23'h123456) fail("reset did not reload PRBS seed");
        seed_sample = dut.random_state;

        // With all four active inputs and output ready, only ports 0..3 occur,
        // every descriptor reports PD_CELL_NUM=3, and accepted choices vary.
        force_all_inputs();
        start_traffic = 1;
        seen_mask = 0;
        samples = 0;
        repeat (80) begin
            @(posedge clk); #1;
            if (dut.arb_fire) begin
                if (dut.next_gnt > 3) fail("scheduler selected disabled port");
                seen_mask = seen_mask | (1 << dut.next_gnt);
                samples = samples + 1;
            end
            if (pkt_valid_out && next_pkt_out) begin
                if (port_out > 3) fail("output port outside active range");
                if (cell_num_out !== 5'd3) fail("output packet cell count is not 3");
            end
        end
        ("INFO samples=%0d seen_mask=%0d final_prbs=%h", samples, seen_mask, dut.random_state);
        if (samples < 20) fail("too few accepted arbitration samples");
        if (seen_mask !== 15) fail("not all four active ports were selected");

        // Fill the depth-2 skid FIFO, then hold downstream backpressure.
        next_pkt_out = 0;
        repeat (20) @(posedge clk);
        #1;
        held_prbs = dut.random_state;
        held_gnt = dut.next_gnt;
        repeat (8) begin
            @(posedge clk); #1;
            if (dut.random_state !== held_prbs) fail("PRBS advanced while arb_fire was blocked");
            if (dut.next_gnt !== held_gnt) fail("candidate changed under skid backpressure");
        end

        // Re-enable consumption: arbitration must resume and packet output recover.
        next_pkt_out = 1;
        repeat (12) @(posedge clk);
        #1;
        if (!dut.arb_fire) fail("arbitration did not resume after backpressure");

        // A second reset must replay the same first selected sequence.
        next_pkt_out = 1;
        rst_n = 0;
        repeat (3) @(posedge clk);
        #1;
        if (dut.random_state !== 23'h123456) fail("second reset did not reload seed");
        rst_n = 1;
        repeat (6) @(posedge clk);
        #1;
        ("INFO replay_prbs=%h first=%h", dut.random_state, seed_sample);
        if (dut.random_state !== seed_sample) begin
            // The first active sample is taken before the first enabled update;
            // compare this point only as a replay sanity check.
            fail("reset replay PRBS state mismatch");
        end
        release_inputs();
        if (errors == 0) $display("PASS: motivation_1 BBM randomized traffic self-check");
        else $display("FAILURES=%0d", errors);
        $finish;
    end
endmodule
