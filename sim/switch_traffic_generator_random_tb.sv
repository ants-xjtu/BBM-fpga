`timescale 1ns / 1ps

module switch_traffic_generator_random_tb;
    reg clk = 0;
    always #5 clk = ~clk;

    reg rst_n = 0;
    reg start_traffic = 0;
    reg next_pkt_out = 0;
    wire [2:0] port_out;
    wire [4:0] cell_num_out;
    wire pkt_valid_out;
    wire [31:0] cell_out;
    wire cell_valid_out;
    wire d_pkt_valid [0:7];

    switch_traffic_generator #(
        .CELL_DATA_WIDTH(32),
        .PD_CELL_NUM(3)
    ) dut (
        .clk(clk), .rst_n(rst_n),
        .start_traffic(start_traffic),
        .d_pkt_valid(d_pkt_valid),
        .port_out(port_out), .cell_num_out(cell_num_out),
        .pkt_valid_out(pkt_valid_out), .next_pkt_out(next_pkt_out),
        .cell_out(cell_out), .cell_valid_out(cell_valid_out),
        .cell_rd(1'b1)
    );

    wire [7:0] input_ready;
    for (genvar p = 0; p < 8; p++) begin : ready_probe
        assign input_ready[p] = dut.genblk1[p].pkt_fifo_i.wdata_rd;
    end

    reg [7:0] expected [0:8191];
    reg [2:0] first_trace [0:8191];
    integer written = 0;
    integer read_count = 0;
    integer epoch = 0;
    integer produced [0:2];
    integer received [0:2];
    integer starts [0:2];
    integer stalls = 0;
    integer fallbacks = 0;
    integer repeats = 0;
    integer first_written = 0;
    integer last_port = -1;
    reg stalled = 0;
    reg output_stalled = 0;
    reg [2:0] held_gnt;
    reg [7:0] held_output;
    reg [22:0] expected_prbs;

    always @(posedge clk) begin
        if (rst_n) begin
            if (stalled && (!dut.found || dut.next_gnt !== held_gnt))
                $fatal(1, "Candidate changed during backpressure");
            if (output_stalled && (!pkt_valid_out ||
                {port_out, cell_num_out} !== held_output))
                $fatal(1, "Output changed during backpressure");

            for (integer p = 0; p < 8; p++) begin
                if (dut.pkt_valid_in[p]) begin
                    if (!input_ready[p])
                        $fatal(1, "Input FIFO overflow on port %0d", p);
                    if (!(p == 0 || p == 2 || p == 4))
                        $fatal(1, "Unexpected active input %0d", p);
                    produced[p / 2]++;
                end
                if (dut.pkt_valid[p] && dut.next_pkt[p] &&
                    !(dut.arb_fire && dut.next_gnt == p))
                    $fatal(1, "Unexpected input FIFO pop");
            end

            expected_prbs = dut.random_state;
            if (dut.arb_fire) begin
                if (!(dut.next_gnt == 0 || dut.next_gnt == 2 || dut.next_gnt == 4))
                    $fatal(1, "Inactive input selected");
                if (!dut.pkt_valid[dut.next_gnt] || !dut.next_pkt[dut.next_gnt])
                    $fatal(1, "Accepted descriptor without input pop");
                if (written >= 8192) $fatal(1, "Scoreboard overflow");
                expected[written] = {dut.port[dut.next_gnt], dut.cell_num[dut.next_gnt]};
                if (epoch == 0) first_trace[written] = dut.next_gnt;
                else if (first_trace[written] !== dut.next_gnt)
                    $fatal(1, "Sequence changed after reset at %0d", written);
                written++;
                starts[dut.random_start / 2]++;
                if (last_port == dut.next_gnt) repeats++;
                last_port = dut.next_gnt;
                if (dut.next_gnt != dut.random_start) fallbacks++;
                expected_prbs = {dut.random_state[21:0],
                    dut.random_state[17] ^ dut.random_state[22]};
            end

            if (pkt_valid_out && next_pkt_out) begin
                if (read_count >= written ||
                    {port_out, cell_num_out} !== expected[read_count])
                    $fatal(1, "Descriptor mismatch at %0d", read_count);
                received[port_out]++;
                read_count++;
            end

            stalled = dut.found && !dut.next_pkt_reg;
            held_gnt = dut.next_gnt;
            if (stalled) stalls++;
            output_stalled = pkt_valid_out && !next_pkt_out;
            held_output = {port_out, cell_num_out};
            #2;
            if (dut.random_state !== expected_prbs)
                $fatal(1, "PRBS advanced without acceptance or failed to advance");
        end
    end

    initial begin
        for (epoch = 0; epoch < 2; epoch++) begin
            @(negedge clk);
            rst_n = 0;
            start_traffic = 0;
            next_pkt_out = 0;
            written = 0;
            read_count = 0;
            stalled = 0;
            output_stalled = 0;
            stalls = 0;
            fallbacks = 0;
            repeats = 0;
            last_port = -1;
            for (integer p = 0; p < 3; p++) begin
                produced[p] = 0;
                received[p] = 0;
                starts[p] = 0;
            end
            repeat (4) @(negedge clk);
            if (dut.random_state !== 23'h123456)
                $fatal(1, "Reset did not reload seed");
            rst_n = 1;
            repeat (10) @(negedge clk);
            if (dut.found || dut.random_state !== 23'h123456)
                $fatal(1, "Empty-input behavior failed");
            start_traffic = 1;
            for (integer cycle = 0; cycle < 30000; cycle++) begin
                @(negedge clk);
                // Sustained capacity above offered load, with short stalls.
                next_pkt_out = (cycle % 5 == 0) && (cycle % 211 >= 16);
            end
            // Continue clocking input generators through their OFF interval
            // until every already-produced descriptor has drained.
            next_pkt_out = 1;
            repeat (128) @(negedge clk);
            start_traffic = 0;
            repeat (128) @(negedge clk);
            if (written != read_count || pkt_valid_out)
                $fatal(1, "Descriptors did not drain");
            for (integer p = 0; p < 3; p++) begin
                if (produced[p] == 0 || produced[p] != received[p])
                    $fatal(1, "Loss/duplication for VOQ %0d: %0d -> %0d",
                        p, produced[p], received[p]);
                if (starts[p] == 0) $fatal(1, "Random start missed port");
            end
            if (stalls == 0 || fallbacks == 0 || repeats == 0)
                $fatal(1, "Missing stall/fallback/repeated-selection coverage");
            if (epoch == 0) first_written = written;
            else if (written != first_written)
                $fatal(1, "Descriptor count changed after reset");
            $display("PASS epoch=%0d descriptors=%0d starts=%0d,%0d,%0d stalls=%0d fallbacks=%0d repeats=%0d",
                epoch, written, starts[0], starts[1], starts[2], stalls, fallbacks, repeats);
        end
        $finish;
    end

    initial begin
        #1000000;
        $fatal(1, "Timeout");
    end
endmodule
