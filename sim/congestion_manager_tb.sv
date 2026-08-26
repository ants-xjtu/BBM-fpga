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
    parameter STOP_EVICT_TH = 1;
    parameter AQM_DROP_TH = 6;
    parameter RANK_WIDTH = 16;
    parameter WBUFFER_ADDR_WIDTH = 8;
    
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

    assign sram_write_en = admission_grant_map[sram_enqueue_port] == ENQ_SRAM;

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
        .STOP_EVICT_TH(STOP_EVICT_TH),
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

    initial begin
        rst_n = 0;
        sram_enqueue = 0;
        sram_dequeue = 0;
        dram_enqueue = 0;
        dram_dequeue = 0;
        pkt_drop = 0;
        sram_read_en = 0;
        wbuffer_usage = 0;
        min_rank = 0;
        median_rank = 0;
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
                    sram_enqueue = (admission_grant_map[sram_enqueue_port] == ENQ_SRAM);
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
                    pkt_drop = (admission_grant_map[sram_enqueue_port] == AQM_DROP) ||
                               (admission_grant_map[sram_enqueue_port] == DT_DROP);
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

        #1000;
        $finish;
    end

endmodule
