`timescale 1ns / 1ps

module sram_enqueue_tb;

    localparam CELL_DATA_WIDTH = 8;
    localparam SRAM_ADDR_WIDTH = 4;
    localparam CELL_NUM_WIDTH = 5;
    localparam PORT_WIDTH = 2;
    localparam PORT_NUM = 4;

    localparam AQM_DROP = 2'b00;
    localparam DT_DROP = 2'b01;
    localparam ENQ_SRAM = 2'b10;
    localparam ENQ_DRAM = 2'b11;

    reg clk = 0;
    reg rst_n = 0;

    reg [PORT_WIDTH-1:0] port_in = 0;
    reg [CELL_NUM_WIDTH-1:0] cell_num_in = 0;
    reg pkt_valid = 0;
    wire next_pkt;

    wire pkt_drop;
    wire sram_enqueue;
    wire [PORT_WIDTH-1:0] sram_enqueue_port;
    wire [CELL_NUM_WIDTH-1:0] sram_enqueue_cell_num;
    wire [SRAM_ADDR_WIDTH-1:0] sram_enqueue_start_buffer;

    reg [CELL_DATA_WIDTH-1:0] cell_in = 0;
    reg cell_valid_in = 0;
    wire cell_rd;

    wire [CELL_DATA_WIDTH-1:0] cell_write_to_sram;
    wire sram_write_en;
    reg [SRAM_ADDR_WIDTH-1:0] sram_write_addr = 0;

    wire dram_write_en;
    wire [CELL_DATA_WIDTH-1:0] cell_write_to_dram;
    wire [PORT_WIDTH-1:0] cell_write_to_dram_port;

    reg [1:0] admission_grant_map [0:PORT_NUM-1];
    wire running;

    sram_enqueue #(
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .SRAM_ADDR_WIDTH(SRAM_ADDR_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .PORT_WIDTH(PORT_WIDTH),
        .PORT_NUM(PORT_NUM),
        .TCQ(0)
    ) dut (
        .clk(clk),
        .rst_n(rst_n),
        .port_in(port_in),
        .cell_num_in(cell_num_in),
        .pkt_valid(pkt_valid),
        .next_pkt(next_pkt),
        .pkt_drop(pkt_drop),
        .sram_enqueue(sram_enqueue),
        .sram_enqueue_port(sram_enqueue_port),
        .sram_enqueue_cell_num(sram_enqueue_cell_num),
        .sram_enqueue_start_buffer(sram_enqueue_start_buffer),
        .cell_in(cell_in),
        .cell_valid_in(cell_valid_in),
        .cell_rd(cell_rd),
        .cell_write_to_sram(cell_write_to_sram),
        .sram_write_en(sram_write_en),
        .sram_write_addr(sram_write_addr),
        .dram_write_en(dram_write_en),
        .cell_write_to_dram(cell_write_to_dram),
        .cell_write_to_dram_port(cell_write_to_dram_port),
        .admission_grant_map(admission_grant_map),
        .running(running)
    );

    always #5 clk = ~clk;

    always @(posedge clk) begin
        if (rst_n && sram_write_en && dram_write_en)
            $fatal(1, "SRAM and DRAM write enables asserted together");
    end

    task automatic sample_outputs;
        input integer expected_sram_path;
        input integer expected_dram_path;
        inout integer sram_write_count;
        inout integer dram_write_count;
        inout integer sram_enqueue_count;
        inout integer drop_count;
        begin
            if (sram_write_en)
                sram_write_count = sram_write_count + 1;
            if (dram_write_en)
                dram_write_count = dram_write_count + 1;
            if (sram_enqueue)
                sram_enqueue_count = sram_enqueue_count + 1;
            if (pkt_drop)
                drop_count = drop_count + 1;

            if (sram_write_en && !expected_sram_path)
                $fatal(1, "unexpected SRAM write");
            if (dram_write_en && !expected_dram_path)
                $fatal(1, "unexpected DRAM write");
            if (sram_write_en && cell_write_to_sram !== cell_in)
                $fatal(1, "SRAM data path mismatch");
            if (dram_write_en && cell_write_to_dram !== cell_in)
                $fatal(1, "DRAM data path mismatch");
            if (dram_write_en && cell_write_to_dram_port !== port_in)
                $fatal(1, "DRAM port was not held for the packet");
        end
    endtask

    task automatic run_packet;
        input [1:0] initial_grant;
        input [1:0] changed_grant;
        input integer expected_sram_writes;
        input integer expected_dram_writes;
        input integer expected_sram_enqueues;
        input integer expected_drops;
        integer sram_write_count;
        integer dram_write_count;
        integer sram_enqueue_count;
        integer drop_count;
        integer sample_idx;
        begin
            sram_write_count = 0;
            dram_write_count = 0;
            sram_enqueue_count = 0;
            drop_count = 0;

            while (next_pkt !== 1'b1)
                @(posedge clk);

            @(negedge clk);
            admission_grant_map[port_in] = initial_grant;
            cell_num_in = 4;
            cell_in = cell_in + 1;
            cell_valid_in = 1;
            pkt_valid = 1;

            // IDLE accepts the packet and enters PD_JUDGE.
            @(posedge clk);
            #1;
            pkt_valid = 0;
            sample_outputs(expected_sram_writes != 0,
                           expected_dram_writes != 0,
                           sram_write_count, dram_write_count,
                           sram_enqueue_count, drop_count);

            // PD_JUDGE selects the path. Change the map only after that edge;
            // the remaining cells must follow the state-latched decision.
            @(posedge clk);
            #1;
            sample_outputs(expected_sram_writes != 0,
                           expected_dram_writes != 0,
                           sram_write_count, dram_write_count,
                           sram_enqueue_count, drop_count);
            admission_grant_map[port_in] = changed_grant;

            for (sample_idx = 0; sample_idx < 2; sample_idx = sample_idx + 1) begin
                @(posedge clk);
                #1;
                cell_in = cell_in + 1;
                sample_outputs(expected_sram_writes != 0,
                               expected_dram_writes != 0,
                               sram_write_count, dram_write_count,
                               sram_enqueue_count, drop_count);
            end

            // The next edge leaves the packet's LAST state.
            @(posedge clk);
            #1;
            cell_valid_in = 0;

            if (sram_write_en || dram_write_en || sram_enqueue || pkt_drop)
                $fatal(1, "packet outputs remained asserted after LAST state");
            if (sram_write_count != expected_sram_writes)
                $fatal(1, "SRAM write count expected %0d, got %0d",
                       expected_sram_writes, sram_write_count);
            if (dram_write_count != expected_dram_writes)
                $fatal(1, "DRAM write count expected %0d, got %0d",
                       expected_dram_writes, dram_write_count);
            if (sram_enqueue_count != expected_sram_enqueues)
                $fatal(1, "SRAM enqueue count expected %0d, got %0d",
                       expected_sram_enqueues, sram_enqueue_count);
            if (drop_count != expected_drops)
                $fatal(1, "drop count expected %0d, got %0d",
                       expected_drops, drop_count);
        end
    endtask

    integer i;
    initial begin
        for (i = 0; i < PORT_NUM; i = i + 1)
            admission_grant_map[i] = AQM_DROP;

        repeat (2) @(posedge clk);
        @(negedge clk);
        rst_n = 1;

        @(posedge clk);
        #1;
        if (!running || !cell_rd || !next_pkt)
            $fatal(1, "module did not enter the ready state after reset");

        port_in = 0;
        run_packet(ENQ_SRAM, ENQ_DRAM, 4, 0, 1, 0);

        port_in = 1;
        run_packet(ENQ_DRAM, ENQ_SRAM, 0, 4, 0, 0);

        port_in = 2;
        run_packet(AQM_DROP, ENQ_SRAM, 0, 0, 0, 1);

        port_in = 3;
        run_packet(DT_DROP, ENQ_DRAM, 0, 0, 0, 1);

        $display("sram_enqueue_tb: PASS");
        $finish;
    end

endmodule
