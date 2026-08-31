`timescale 1ns / 1ps

module congestion_manager_tb(

    );

    parameter PORT_NUM = 4;
    parameter PORT_WIDTH = 4;
    parameter SRAM_ADDR_WIDTH = 6;
    parameter PD_NUM_WIDTH = 8;
    parameter DRAM_BUCKET_ADDR_WIDTH = 8;
    parameter CELL_NUM_WIDTH = 5;
    parameter VOQ_DEPTH_WIDTH = 8;
    parameter PACKED_PD_NUM = 2;
    parameter PD_CELL_NUM = 3;
    parameter LOW_EVICT_TH = 1;
    parameter AQM_DROP_TH = 64;
    parameter RANK_WIDTH = 16;
    parameter WBUFFER_ADDR_WIDTH = 8;
    parameter ROUTE_SRAM_QUOTA = 1;
    parameter ROUTE_DRAM_QUOTA = 1;

    localparam ROUTE_PERIOD = ROUTE_SRAM_QUOTA + ROUTE_DRAM_QUOTA;
    localparam ROUTE_TEST_PACKETS = 2 * ROUTE_PERIOD;
    localparam ROUTE_SRAM_ACCEPTED = 2 * ROUTE_SRAM_QUOTA;
    localparam ROUTE_DRAM_ACCEPTED = 2 * ROUTE_DRAM_QUOTA + 1;
    localparam INITIAL_SRAM_PACKETS = LOW_EVICT_TH + 1;
    localparam EXPECTED_ACCEPTED =
        2 * INITIAL_SRAM_PACKETS + ROUTE_TEST_PACKETS + 2;
    
    // clock and reset
    reg clk;
    reg rst_n;
    // pkt num
    wire [PD_NUM_WIDTH-1:0] total_pkt;
    wire [PD_NUM_WIDTH-1:0] accepted_pkt;
    wire [PD_NUM_WIDTH-1:0] dropped_pkt [0:PORT_NUM-1];
    wire [PD_NUM_WIDTH-1:0] total_dropped_pkt;
    // wire [PD_NUM_WIDTH-1:0] sram_buffered_pkt;
    // wire [PD_NUM_WIDTH-1:0] dram_buffered_pkt;
    // cell num
    wire [SRAM_ADDR_WIDTH:0] free_sram_cells;
    // voq info
    wire [SRAM_ADDR_WIDTH-1:0] sram_voq_len [0:PORT_NUM-1];
    wire [VOQ_DEPTH_WIDTH-1:0] voq_len [0:PORT_NUM-1]; // numbered as cells
    wire [VOQ_DEPTH_WIDTH-1:0] dram_voq_len [0:PORT_NUM-1]; // numbered as cells
    wire voq_state [0:PORT_NUM-1];
    // sram enqueue
    reg sram_enqueue;
    reg [PORT_WIDTH-1:0] sram_enqueue_port;
    reg sram_write_en;
    // sram dequeue
    reg sram_dequeue;
    reg [PORT_NUM-1:0] sram_dequeue_port;
    reg sram_read_en;
    reg sram_dequeue_to_dram;
    // dram enqueue
    reg dram_enqueue;
    reg dram_write_en;
    reg [PORT_WIDTH-1:0] dram_enqueue_port;
    // dram dequeue
    reg dram_dequeue;
    reg dram_read_en;
    reg [PORT_WIDTH-1:0] dram_dequeue_port;
    // cell control
    reg pkt_drop;
    // admission control
    reg admission_request;
    reg [CELL_NUM_WIDTH-1:0] admission_cell_num = 3;
    reg [PORT_WIDTH-1:0] admission_port;
    wire [1:0] admission_grant_map [0:PORT_NUM-1];
    // BBM rank and write-buffer inputs
    reg [WBUFFER_ADDR_WIDTH:0] wbuffer_usage;
    reg [RANK_WIDTH-1:0] min_rank;
    reg [RANK_WIDTH-1:0] median_rank;
    wire [RANK_WIDTH-1:0] current_rank;
    // start signal
    wire running;
    // current BBM rank step
    wire [RANK_WIDTH-1:0] step [0:PORT_NUM-1];

    localparam [1:0] AQM_DROP = 2'b00;
    localparam [1:0] DT_DROP  = 2'b01;
    localparam [1:0] ENQ_SRAM = 2'b10;
    localparam [1:0] ENQ_DRAM = 2'b11;


    congestion_manager #(
        .PORT_NUM(PORT_NUM),
        .PORT_WIDTH(PORT_WIDTH),
        .SRAM_ADDR_WIDTH(SRAM_ADDR_WIDTH),
        .PD_NUM_WIDTH(PD_NUM_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .RANK_WIDTH(RANK_WIDTH),
        .WBUFFER_ADDR_WIDTH(WBUFFER_ADDR_WIDTH),
        .VOQ_DEPTH_WIDTH(VOQ_DEPTH_WIDTH),
        .PACKED_PD_NUM(PACKED_PD_NUM),
        .LOW_EVICT_TH(LOW_EVICT_TH),
        .AQM_DROP_TH(AQM_DROP_TH),
        .ROUTE_SRAM_QUOTA(ROUTE_SRAM_QUOTA),
        .ROUTE_DRAM_QUOTA(ROUTE_DRAM_QUOTA)
    ) UUT (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // pkt num
        .total_pkt(total_pkt),
        .accepted_pkt(accepted_pkt),
        .dropped_pkt(dropped_pkt),
        .total_dropped_pkt(total_dropped_pkt),
        // .sram_buffered_pkt(sram_buffered_pkt),
        // .dram_buffered_pkt(dram_buffered_pkt),
        // cell num
        .free_sram_cells(free_sram_cells),
        // queue
        .sram_voq_len(sram_voq_len),
        .voq_len(voq_len),
        .dram_voq_len(dram_voq_len),
        .voq_state(voq_state),
        // sram enqueue
        .sram_enqueue(sram_enqueue),
        .sram_write_en(sram_write_en),
        .sram_enqueue_port(sram_enqueue_port),
        // sram dequeue
        .sram_dequeue(sram_dequeue),
        .sram_read_en(sram_read_en),
        .sram_dequeue_port(sram_dequeue_port),
        .sram_dequeue_to_dram(sram_dequeue_to_dram),
        // dram enqueue
        .dram_enqueue(dram_enqueue),
        .dram_write_en(dram_write_en),
        .dram_enqueue_port(dram_enqueue_port),
        // dram dequeue
        .dram_dequeue(dram_dequeue),
        .dram_read_en(dram_read_en),
        .dram_dequeue_port(dram_dequeue_port),
        // cell control
        .pkt_drop(pkt_drop),
        // admission control
        .wbuffer_usage(wbuffer_usage),
        .min_rank(min_rank),
        .median_rank(median_rank),
        .current_rank(current_rank),
        .admission_request(admission_request),
        .admission_cell_num(admission_cell_num),
        .admission_port(admission_port),
        .admission_grant_map(admission_grant_map),
        // current rank step
        .step(step),
        // start signal
        .running(running)
    );

    always begin
        clk = 1'b1;
        #5;
        clk = 1'b0;
        #5;
    end
    
    initial begin
        $dumpfile("congestion_manager_tb.vcd");
        $dumpvars(0, congestion_manager_tb);
    end

    integer errors;

    task automatic check_grant;
        input [1:0] expected;
        input [127:0] name;
        begin
            if (admission_grant_map[0] !== expected) begin
                $display("FAIL %0s at %0t: expected grant %b, got %b",
                         name, $time, expected, admission_grant_map[0]);
                errors = errors + 1;
            end
        end
    endtask

    // Issue one admission request.  A committed request completes the
    // selected storage-side handshake; an uncommitted request models a drop.
    task automatic send_packet;
        input [1:0] expected;
        input commit;
        input [127:0] name;
        begin
            @(negedge clk);
            admission_port = 0;
            admission_request = 1;
            @(posedge clk);
            #2;
            check_grant(expected, name);
            admission_request = 0;

            if (commit && expected == ENQ_SRAM) begin
                @(negedge clk);
                sram_enqueue_port = 0;
                sram_enqueue = 1;
                sram_write_en = 1;
                @(negedge clk);
                sram_enqueue = 0;
                sram_write_en = 0;
            end
            else if (commit && expected == ENQ_DRAM) begin
                @(negedge clk);
                dram_enqueue_port = 0;
                dram_write_en = 1;
                dram_enqueue = 1;
                @(negedge clk);
                dram_write_en = 0;
                dram_enqueue = 0;
            end
            else begin
                // Keep a full request interval between an uncommitted request
                // and the next one so the DUT cannot mistake it for enqueue.
                @(negedge clk);
                if (expected == AQM_DROP || expected == DT_DROP) begin
                    pkt_drop = 1;
                    @(negedge clk);
                    pkt_drop = 0;
                end
            end
        end
    endtask

    task automatic expect_stable_sram;
        input [127:0] name;
        begin
            send_packet(ENQ_SRAM, 1'b1, name);
        end
    endtask

    task automatic send_congest_sequence;
        integer packet_idx;
        begin
            for (packet_idx = 0; packet_idx < ROUTE_TEST_PACKETS; packet_idx = packet_idx + 1) begin
                if ((packet_idx % ROUTE_PERIOD) < ROUTE_DRAM_QUOTA)
                    send_packet(ENQ_DRAM, 1'b1, "congest-dram-quota");
                else
                    send_packet(ENQ_SRAM, 1'b1, "congest-sram-quota");
            end
        end
    endtask

    initial begin
        errors = 0;
        rst_n = 0;
        sram_enqueue = 0;
        sram_write_en = 0;
        sram_enqueue_port = 0;
        sram_dequeue = 0;
        sram_dequeue_port = 0;
        dram_enqueue = 0;
        dram_enqueue_port = 0;
        dram_dequeue = 0;
        dram_dequeue_port = 0;
        pkt_drop = 0;
        sram_read_en = 0;
        sram_dequeue_to_dram = 0;
        dram_write_en = 0;
        dram_read_en = 0;
        admission_request = 0;
        admission_port = 0;
        wbuffer_usage = 0;
        min_rank = 0;
        median_rank = 0;

        repeat (2) @(posedge clk);
        rst_n = 1;
        repeat (2) @(posedge clk);

        // STABLE must route every packet to SRAM.
        repeat (INITIAL_SRAM_PACKETS) begin
            expect_stable_sram("stable-packet");
        end

        // The packet that caused the threshold crossing was still SRAM.
        repeat (4) @(posedge clk);
        if (voq_state[0] !== 1) begin
            $display("FAIL: VOQ did not enter CONGEST after SRAM buildup");
            errors = errors + 1;
        end

        // CONGEST route follows ROUTE_DRAM_QUOTA packets in DRAM, then ROUTE_SRAM_QUOTA packets in SRAM.
        send_congest_sequence();

        // The next DRAM-targeted request is dropped by resource pressure.
        // Since it is not committed, the following request must remain DRAM.
        wbuffer_usage = (1 << WBUFFER_ADDR_WIDTH) - PD_CELL_NUM + 1;
        send_packet(DT_DROP, 0, "congest-drop-no-toggle");
        wbuffer_usage = 0;
        send_packet(ENQ_DRAM, 1, "congest-after-drop");

        // Drain the queue to LOW_EVICT_TH so the DUT enters STABLE and
        // clears its route phase.  SRAM and DRAM reads are counted separately.
        repeat (INITIAL_SRAM_PACKETS + ROUTE_SRAM_ACCEPTED) begin
            @(negedge clk);
            sram_dequeue_port = 0;
            sram_read_en = 1;
            @(negedge clk);
            sram_read_en = 0;
        end
        repeat (ROUTE_DRAM_ACCEPTED) begin
            @(negedge clk);
            dram_dequeue_port = 0;
            dram_read_en = 1;
            @(negedge clk);
            dram_read_en = 0;
        end
        repeat (4) @(posedge clk);
        if (voq_state[0] !== 0) begin
            $display("FAIL: VOQ did not return to STABLE after drain");
            errors = errors + 1;
        end
        expect_stable_sram("stable-reset-packet");
        repeat (4) @(posedge clk);

        // Rebuild the queue and verify that CONGEST restarts at DRAM.
        repeat (INITIAL_SRAM_PACKETS - 1) begin
            expect_stable_sram("stable-rebuild-packet");
        end
        repeat (4) @(posedge clk);
        if (voq_state[0] !== 1) begin
            $display("FAIL: VOQ did not re-enter CONGEST");
            errors = errors + 1;
        end
        send_packet(ENQ_DRAM, 1, "congest-restart-at-dram");

        repeat (4) @(posedge clk);
        if (accepted_pkt !== EXPECTED_ACCEPTED) begin
            $display("FAIL: expected %0d accepted packets, got %0d",
                     EXPECTED_ACCEPTED, accepted_pkt);
            errors = errors + 1;
        end
        if ((total_dropped_pkt !== 1) || (dropped_pkt[0] !== 1)) begin
            $display("FAIL: expected one dropped packet on VOQ 0");
            errors = errors + 1;
        end
        if (total_pkt !== EXPECTED_ACCEPTED + 1) begin
            $display("FAIL: expected %0d total packets, got %0d",
                     EXPECTED_ACCEPTED + 1, total_pkt);
            errors = errors + 1;
        end

        if (errors == 0)
            $display("PASS congestion manager CONGEST route tests");
        else
            $display("FAIL congestion manager route tests: %0d errors", errors);
        $finish;
    end

endmodule
