`timescale 1ns / 1ps

module congestion_manager_tb(

    );

    parameter PORT_NUM = 4;
    parameter PORT_WIDTH = 4;
    parameter SRAM_ADDR_WIDTH = 4;
    parameter PD_NUM_WIDTH = 8;
    parameter DRAM_BUCKET_ADDR_WIDTH = 8;
    parameter CELL_NUM_WIDTH = 5;
    parameter VOQ_DEPTH_WIDTH = 8;
    parameter PACKED_PD_NUM = 2;
    parameter PD_CELL_NUM = 3;
    parameter LOW_EVICT_TH = 1;
    parameter AQM_DROP_TH = 6;
    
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
    wire sram_write_en;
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
    wire admission_grant_map [0:PORT_NUM-1];
    // start signal
    wire running;

    localparam DROP = 0;
    localparam ADMIT = 1;
    localparam STABLE = 0;
    localparam CONGEST = 1;

    assign sram_write_en = admission_grant_map[sram_enqueue_port] == ADMIT;

    congestion_manager #(
        .PORT_NUM(PORT_NUM),
        .PORT_WIDTH(PORT_WIDTH),
        .SRAM_ADDR_WIDTH(SRAM_ADDR_WIDTH),
        .PD_NUM_WIDTH(PD_NUM_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .VOQ_DEPTH_WIDTH(VOQ_DEPTH_WIDTH),
        .PACKED_PD_NUM(PACKED_PD_NUM),
        .LOW_EVICT_TH(LOW_EVICT_TH),
        .AQM_DROP_TH(AQM_DROP_TH)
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
        .admission_request(admission_request),
        .admission_cell_num(admission_cell_num),
        .admission_port(admission_port),
        .admission_grant_map(admission_grant_map),
        // start signal
        .running(running)
    );

    always begin
        clk = 1'b1;
        #5;
        clk = 1'b0;
        #5;
    end

    task check_evict_flags;
        input sram_only;
        input dram_only;
        input integer total_len;
        input integer sram_len;
        input integer free_cells;
        input initial_state;
        input expected_state;
        begin
            @(negedge clk);
            UUT.sram_only_flags[0] = sram_only;
            UUT.dram_only_flags[0] = dram_only;
            UUT.voq_len_reg[0] = total_len;
            UUT.sram_voq_len_reg[0] = sram_len;
            UUT.free_sram_cells_reg = free_cells;
            UUT.voq_state_reg[0] = initial_state;
            @(posedge clk);
            #2;
            if (voq_state[0] !== expected_state) begin
                $fatal(1,
                    "evict flag check failed: sram_only=%0d dram_only=%0d total=%0d sram=%0d free=%0d initial=%0d expected=%0d actual=%0d",
                    sram_only, dram_only, total_len, sram_len, free_cells,
                    initial_state, expected_state, voq_state[0]);
            end
            UUT.sram_only_flags[0] = 0;
            UUT.dram_only_flags[0] = 0;
        end
    endtask
    
    initial begin
        $dumpfile("congestion_manager_tb.vcd");
        $dumpvars(0, congestion_manager_tb);
    end

    initial begin
        rst_n = 0;
        sram_enqueue = 0;
        sram_dequeue = 0;
        dram_enqueue = 0;
        dram_dequeue = 0;
        pkt_drop = 0;
        sram_read_en = 0;
        dram_write_en = 0;
        dram_read_en = 0;

        #11
        rst_n = 1;

        #20
        fork
            // admission control
            begin
                admission_request = 1;
                admission_port = 0;
                #10;
                admission_request = 0;
                
                #20;
                admission_request = 1;
                admission_port = 1;
                #10;
                admission_request = 0;
                
                #20;
                admission_request = 1;
                admission_port = 2;
                #10;
                admission_request = 0;

                #20;
                admission_request = 1;
                admission_port = 3;
                #10;
                admission_request = 0;

                repeat (10) begin
                    #20;
                    admission_request = 1;
                    admission_port = 0;
                    #10;
                    admission_request = 0;
                    
                    #20;
                    admission_request = 1;
                    admission_port = 1;
                    #10;
                    admission_request = 0;
                    
                    #20;
                    admission_request = 1;
                    admission_port = 1;
                    #10;
                    admission_request = 0;

                    #20;
                    admission_request = 1;
                    admission_port = 1;
                    #10;
                    admission_request = 0;
                end
            end

            // sram write
            begin
                sram_enqueue_port = 0;
                #40;
                sram_enqueue_port = 1;
                #30;
                sram_enqueue_port = 2;
                #30;
                sram_enqueue_port = 3;
                
                repeat (10) begin
                    #30;
                    sram_enqueue_port = 0;
                    #30;
                    sram_enqueue_port = 1;
                    #30;
                    sram_enqueue_port = 1;
                    #30;
                    sram_enqueue_port = 1;
                end
            end

            // sram enqueue
            begin
                #30;
                repeat (40) begin
                    sram_enqueue = (admission_grant_map[sram_enqueue_port] == ADMIT);
                    #10;
                    sram_enqueue = 0;
                    #20;
                end
            end

            // sram read
            begin
                #100;
                sram_read_en = 1;
                sram_dequeue_port = 0;
                sram_dequeue_to_dram = 0;
                #30;
                sram_read_en = 1;
                sram_dequeue_port = 1;
                sram_dequeue_to_dram = 0;
                #30;
                sram_read_en = 1;
                sram_dequeue_port = 2;
                sram_dequeue_to_dram = 0;
                #30;
                sram_read_en = 1;
                sram_dequeue_port = 3;
                sram_dequeue_to_dram = 0;
                #30;
                sram_read_en = 1;
                sram_dequeue_port = 0;
                sram_dequeue_to_dram = 0;
                #30;
                sram_read_en = 0;
                #30;
                #30;
                sram_read_en = 1;
                sram_dequeue_port = 0;
                sram_dequeue_to_dram = 0;
                #30;
                sram_read_en = 0;
                #30;
                sram_read_en = 1;
                sram_dequeue_port = 1;
                sram_dequeue_to_dram = 1;
                #30;
                sram_read_en = 1;
                sram_dequeue_port = 1;
                sram_dequeue_to_dram = 1;

                repeat (10) begin
                    #30;
                    sram_read_en = 1;
                    sram_dequeue_port = 0;
                    sram_dequeue_to_dram = 0;
                    #30;
                    sram_read_en = 0;
                    #60;
                    // #30;
                    // sram_read_en = 1;
                    // sram_dequeue_port = 0;
                    // sram_dequeue_to_dram = 1;
                end
            end

            // sram dequeue
            begin
                #120;
                repeat (4) begin
                    sram_dequeue = 1;
                    #10;
                    sram_dequeue = 0;
                    #20;
                end
                sram_dequeue = 1;
                #10;
                sram_dequeue = 0;
                #20;
                #60;
                sram_dequeue = 1;
                #10;
                sram_dequeue = 0;
                #20;
                #30;
                sram_dequeue = 1;
                #10;
                sram_dequeue = 0;
                #20;
                sram_dequeue = 1;
                #10;
                sram_dequeue = 0;
                #20;
                repeat(10) begin
                    sram_dequeue = 1;
                    #10;
                    sram_dequeue = 0;
                    #20;
                    #90;
                end
            end

            // pkt drop
            begin
                #30;
                repeat (40) begin
                    pkt_drop = (admission_grant_map[sram_enqueue_port] == DROP);
                    #10;
                    pkt_drop = 0;
                    #20;
                end
            end

            // dram write
            begin
                #480;
                repeat (6) begin
                    dram_write_en = 1;
                    dram_enqueue_port = 1;
                    #10;
                end
                dram_write_en = 0;
            end

            // dram enqueue
            begin
                #530;
                repeat (1) begin
                    dram_enqueue = 1;
                    #10;
                    dram_enqueue = 0;
                    #50;
                end
            end

            // dram read
            begin
                #630;
                repeat (6) begin
                    dram_read_en = 1;
                    dram_dequeue_port = 1;
                    #10;
                end
                dram_read_en = 0;
            end

            // dram dequeue
            begin
                #680;
                repeat (1) begin
                    dram_dequeue = 1;
                    #10;
                    dram_dequeue = 0;
                    #50;
                end
            end
        join

        check_evict_flags(1, 0, LOW_EVICT_TH + 1, LOW_EVICT_TH + 1, 0,
                          CONGEST, STABLE);
        check_evict_flags(0, 1, LOW_EVICT_TH + 1, 0, 0,
                          STABLE, CONGEST);
        check_evict_flags(0, 1, LOW_EVICT_TH, 0, 0,
                          CONGEST, STABLE);
        check_evict_flags(0, 0, LOW_EVICT_TH + 1, 1, 0,
                          STABLE, CONGEST);
        check_evict_flags(1, 1, LOW_EVICT_TH + 1, 1, 0,
                          CONGEST, STABLE);
        check_evict_flags(0, 0, LOW_EVICT_TH + 1, 4, 4,
                          STABLE, STABLE);
        check_evict_flags(0, 0, LOW_EVICT_TH + 1, 5, 4,
                          STABLE, CONGEST);

        #1000;
        $finish;
    end

endmodule
