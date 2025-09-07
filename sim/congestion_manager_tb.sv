`timescale 1ns / 1ps

module congestion_manager_tb(

    );

    parameter PORT_NUM = 4;
    parameter PORT_WIDTH = 4;
    parameter SRAM_ADDR_WIDTH = 12;
    parameter PD_NUM_WIDTH = 64;
    parameter DRAM_BUCKET_ADDR_WIDTH = 16;
    parameter CELL_NUM_WIDTH = 5;
    parameter CONGEST_HIGH_TH = 8;
    parameter CONGEST_LOW_TH = 4;
    
    // clock and reset
    reg clk;
    reg rst_n;
    // pkt num
    wire [PD_NUM_WIDTH-1:0] total_pkt;
    wire [PD_NUM_WIDTH-1:0] accepted_pkt;
    wire [PD_NUM_WIDTH-1:0] dropped_pkt;
    wire [PD_NUM_WIDTH-1:0] sram_buffered_pkt;
    wire [PD_NUM_WIDTH-1:0] dram_buffered_pkt;
    // cell num
    wire [SRAM_ADDR_WIDTH:0] free_sram_cells;
    // dram bucket num
    wire [DRAM_BUCKET_ADDR_WIDTH:0] free_dram_buckets;
    // queue
    wire [SRAM_ADDR_WIDTH:0] sram_voq_len [0:PORT_NUM-1];
    wire sram_voq_enter_congest_state [0:PORT_NUM-1];
    wire sram_voq_remove_congest_state [0:PORT_NUM-1];
    // control signal
    reg sram_enqueue;
    reg [PORT_WIDTH-1:0] sram_enqueue_port;
    reg [CELL_NUM_WIDTH-1:0] sram_enqueue_cell_num = 3;
    reg sram_dequeue;
    reg [PORT_NUM-1:0] sram_dequeue_port;
    reg [CELL_NUM_WIDTH-1:0] sram_dequeue_cell_num = 3;
    reg dram_enqueue;
    reg [CELL_NUM_WIDTH-1:0] dram_enqueue_packed_pkt_num = 10;
    reg dram_dequeue;
    reg [CELL_NUM_WIDTH-1:0] dram_dequeue_packed_pkt_num = 10;
    reg pkt_drop;
    reg sram_write_en;
    reg sram_read_en;
    reg alloc_dram_bucket;
    reg free_dram_bucket;
    // start signal
    wire running;

    congestion_manager #(
        .PORT_NUM(PORT_NUM),
        .PORT_WIDTH(PORT_WIDTH),
        .SRAM_ADDR_WIDTH(SRAM_ADDR_WIDTH),
        .PD_NUM_WIDTH(PD_NUM_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .CONGEST_HIGH_TH(CONGEST_HIGH_TH),
        .CONGEST_LOW_TH(CONGEST_LOW_TH)
    ) UUT (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // pkt num
        .total_pkt(total_pkt),
        .accepted_pkt(accepted_pkt),
        .dropped_pkt(dropped_pkt),
        .sram_buffered_pkt(sram_buffered_pkt),
        .dram_buffered_pkt(dram_buffered_pkt),
        // cell num
        .free_sram_cells(free_sram_cells),
        // dram bucket num
        .free_dram_buckets(free_dram_buckets),
        // queue
        .sram_voq_len(sram_voq_len),
        .sram_voq_enter_congest_state(sram_voq_enter_congest_state),
        .sram_voq_remove_congest_state(sram_voq_remove_congest_state),
        // control signal
        .sram_enqueue(sram_enqueue),
        .sram_enqueue_port(sram_enqueue_port),
        .sram_enqueue_cell_num(sram_enqueue_cell_num),
        .sram_dequeue(sram_dequeue),
        .sram_dequeue_cell_num(sram_dequeue_cell_num),
        .sram_dequeue_port(sram_dequeue_port),
        .dram_enqueue(dram_enqueue),
        .dram_enqueue_packed_pkt_num(dram_enqueue_packed_pkt_num),
        .dram_dequeue(dram_dequeue),
        .dram_dequeue_packed_pkt_num(dram_dequeue_packed_pkt_num),
        .pkt_drop(pkt_drop),
        .sram_write_en(sram_write_en),
        .sram_read_en(sram_read_en),
        .alloc_dram_bucket(alloc_dram_bucket),
        .free_dram_bucket(free_dram_bucket),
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
        sram_write_en = 0;
        sram_read_en = 0;
        alloc_dram_bucket = 0;
        free_dram_bucket = 0;

        #11
        rst_n = 1;

        #20
        fork
            // sram write
            begin
                repeat(24) begin
                    sram_write_en = 1;
                    #10;
                end
                sram_write_en = 0;

                #80;
                repeat(30) begin
                    sram_write_en = 1;
                    #10;
                end
                sram_write_en = 0;
            end

            // sram enqueue
            begin
                #20;
                repeat(2) begin
                    sram_enqueue = 1;
                    sram_enqueue_port = 0;
                    #10
                    sram_enqueue = 0;

                    #20;
                    sram_enqueue = 1;
                    sram_enqueue_port = 1;
                    #10
                    sram_enqueue = 0;

                    #20;
                    sram_enqueue = 1;
                    sram_enqueue_port = 2;
                    #10
                    sram_enqueue = 0;

                    #20;
                    sram_enqueue = 1;
                    sram_enqueue_port = 3;
                    #10
                    sram_enqueue = 0;

                    #20;
                end
                sram_enqueue = 0;

                #100;
                repeat(10) begin
                    sram_enqueue = 1;
                    sram_enqueue_port = 0;
                    #10;
                    sram_enqueue = 0;
                    #20;
                end
                sram_enqueue = 0;
            end

            // sram read
            begin
                #100;
                repeat(24) begin
                    sram_read_en = 1;
                    #10;
                end
                sram_read_en = 0;

                #300
                repeat (30) begin
                    sram_read_en = 1;
                    #10;
                end
                sram_read_en = 0;
            end

            // sram dequeue
            begin
                #120;
                repeat(2) begin
                    sram_dequeue = 1;
                    sram_dequeue_port = 0;
                    #10
                    sram_dequeue = 0;

                    #20;
                    sram_dequeue = 1;
                    sram_dequeue_port = 1;
                    #10
                    sram_dequeue = 0;

                    #20;
                    sram_dequeue = 1;
                    sram_dequeue_port = 2;
                    #10
                    sram_dequeue = 0;

                    #20;
                    sram_dequeue = 1;
                    sram_dequeue_port = 3;
                    #10
                    sram_dequeue = 0;

                    #20;
                end
                sram_dequeue = 0;

                #320
                repeat (10) begin
                    sram_dequeue = 1;
                    sram_dequeue_port = 0;
                    #10
                    sram_dequeue = 0;
                    #20;
                end
                sram_dequeue = 0;

            end

            // pkt drop
            begin
                #300;
                repeat(10) begin
                    pkt_drop = 1;
                    #10;
                    pkt_drop = 0;
                    #20;
                end
                pkt_drop = 0;
            end

            // dram enqueue
            begin
                #900;
                dram_enqueue = 1;
                alloc_dram_bucket = 1;
                #10;
                dram_enqueue = 0;
                alloc_dram_bucket = 0;
            end

            // dram dequeue
            begin
                #920
                dram_dequeue = 1;
                free_dram_bucket = 1;
                #10;
                dram_dequeue = 0;
                free_dram_bucket = 0;
            end
        join

        #1000;
        $finish;
    end

endmodule
