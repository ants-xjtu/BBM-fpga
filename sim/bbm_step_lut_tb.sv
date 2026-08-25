`timescale 1ns / 1ps

module bbm_step_lut_tb;

    localparam PORT_NUM = 2;
    localparam PORT_WIDTH = 1;
    localparam RANK_WIDTH = 16;

    reg clk = 0;
    reg rst_n = 0;

    reg sram_enqueue = 0;
    reg sram_write_en = 0;
    reg [PORT_WIDTH-1:0] sram_enqueue_port = 0;
    reg sram_dequeue = 0;
    reg sram_read_en = 0;
    reg [PORT_WIDTH-1:0] sram_dequeue_port = 0;
    reg sram_dequeue_to_dram = 0;
    reg dram_enqueue = 0;
    reg dram_write_en = 0;
    reg [PORT_WIDTH-1:0] dram_enqueue_port = 0;
    reg dram_dequeue = 0;
    reg dram_read_en = 0;
    reg [PORT_WIDTH-1:0] dram_dequeue_port = 0;
    reg pkt_drop = 0;
    reg admission_request = 0;
    reg [4:0] admission_cell_num = 0;
    reg [PORT_WIDTH-1:0] admission_port = 0;

    wire [RANK_WIDTH-1:0] step [0:PORT_NUM-1];

    always #5 clk = ~clk;

    congestion_manager #(
        .PORT_NUM(PORT_NUM),
        .PORT_WIDTH(PORT_WIDTH),
        .SRAM_ADDR_WIDTH(12),
        .PD_NUM_WIDTH(32),
        .CELL_NUM_WIDTH(5),
        .DRAM_BUCKET_ADDR_WIDTH(14),
        .VOQ_DEPTH_WIDTH(15),
        .RANK_WIDTH(RANK_WIDTH),
        .TCQ(1)
    ) dut (
        .clk(clk),
        .rst_n(rst_n),
        .sram_enqueue(sram_enqueue),
        .sram_write_en(sram_write_en),
        .sram_enqueue_port(sram_enqueue_port),
        .sram_dequeue(sram_dequeue),
        .sram_read_en(sram_read_en),
        .sram_dequeue_port(sram_dequeue_port),
        .sram_dequeue_to_dram(sram_dequeue_to_dram),
        .dram_enqueue(dram_enqueue),
        .dram_write_en(dram_write_en),
        .dram_enqueue_port(dram_enqueue_port),
        .dram_dequeue(dram_dequeue),
        .dram_read_en(dram_read_en),
        .dram_dequeue_port(dram_dequeue_port),
        .pkt_drop(pkt_drop),
        .admission_request(admission_request),
        .admission_cell_num(admission_cell_num),
        .admission_port(admission_port),
        .step(step)
    );

    initial begin
        repeat (2) @(posedge clk);
        rst_n = 1;
        @(posedge clk);
        #2;

        if (dut.step_lut[0] !== 8'hff ||
            dut.step_lut[9] !== 8'he3 ||
            dut.step_lut[16] !== 8'h80 ||
            dut.step_lut[127] !== 8'h10) begin
            $fatal(1, "BBM step lookup table contents are incorrect");
        end

        // Both VOQs update in the same cycle from the shared logical table.
        @(negedge clk);
        dut.lambda[0] = 127;
        dut.mu[0] = 0;
        dut.lambda[1] = 63;
        dut.mu[1] = 64;

        @(posedge clk);
        #2;
        if (step[0] !== 16'd16)
            $fatal(1, "diff=127 expected step=16, got %0d", step[0]);
        if (step[1] !== 16'd255)
            $fatal(1, "lambda<=mu expected step=255, got %0d", step[1]);

        // A naturally reachable sum of 128 exercises an even positive diff.
        @(negedge clk);
        dut.lambda[0] = 72;
        dut.mu[0] = 56;

        @(posedge clk);
        #2;
        if (step[0] !== 16'd128)
            $fatal(1, "diff=16 expected step=128, got %0d", step[0]);

        // An event present during step update seeds the next window.
        @(negedge clk);
        dut.lambda[0] = 63;
        dut.mu[0] = 64;
        dut.sram_write_en_reg[0] = 1'b1;

        @(posedge clk);
        #2;
        if (step[0] !== 16'd255)
            $fatal(1, "boundary update expected step=255, got %0d", step[0]);
        if (dut.lambda[0] !== 1 || dut.mu[0] !== 0)
            $fatal(1, "update-cycle event was not carried into the next window");

        $display("bbm_step_lut_tb: PASS");
        $finish;
    end

endmodule
